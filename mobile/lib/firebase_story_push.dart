import 'dart:async';
import 'dart:convert';
import 'dart:ui' show DartPluginRegistrant;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api.dart';
import 'story_push.dart';

class AndroidStoryPush implements StoryPushDevice {
  AndroidStoryPush._();

  final _local = FlutterLocalNotificationsPlugin();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  AndroidFlutterLocalNotificationsPlugin get _android => _local
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;

  static Future<AndroidStoryPush?> initialize(
    StoryPushController controller,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    final device = AndroidStoryPush._();
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(_onBackground);
      void tapped(String? raw) {
        if (raw == null) return;
        try {
          final data = jsonDecode(raw);
          if (data case {
            'scope': final String scope,
            'event': final String payload,
          }) {
            if (StoryReadyEvent.fromPayload(payload)
                case final StoryReadyEvent event) {
              unawaited(controller.tapped(event, scope: scope));
            }
          }
        } on FormatException {
          // Ignore stale or malformed notification payloads.
        }
      }

      await device._initializeLocal((response) => tapped(response.payload));
      final launch = await device._local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        tapped(launch?.notificationResponse?.payload);
      }
      device._subscriptions.addAll([
        FirebaseMessaging.onMessage.listen((message) {
          if (StoryReadyEvent.fromData(message.data)
              case final StoryReadyEvent event) {
            unawaited(controller.receive(event));
          }
        }),
        FirebaseMessaging.instance.onTokenRefresh.listen((token) {
          unawaited(controller.refresh(rotatedToken: token));
        }, onError: (Object _) {}),
      ]);
      return device;
    } on Object {
      await device.dispose();
      return null;
    }
  }

  Future<void> _initializeLocal([
    void Function(NotificationResponse)? onTap,
  ]) async {
    await _local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_story_ready'),
      ),
      onDidReceiveNotificationResponse: onTap,
    );
  }

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }

  @override
  Future<bool> allowed() async =>
      await _android.areNotificationsEnabled() ?? false;

  @override
  Future<bool> requestPermission() async =>
      await _android.requestNotificationsPermission() ?? false;

  @override
  Future<String?> currentToken() async {
    final messaging = FirebaseMessaging.instance;
    await messaging.setAutoInitEnabled(true);
    return messaging.getToken();
  }

  @override
  Future<void> deleteToken() async {
    final messaging = FirebaseMessaging.instance;
    await messaging.setAutoInitEnabled(false);
    await messaging.deleteToken();
  }

  @override
  Future<void> show(int id, StoryReadyEvent event, String scope) => _local.show(
    id,
    StoryReadyEvent.title,
    null,
    const NotificationDetails(
      android: AndroidNotificationDetails(
        'pet_story_ready',
        'Сказки питомца',
        importance: Importance.high,
        priority: Priority.high,
        onlyAlertOnce: true,
      ),
    ),
    payload: jsonEncode({'scope': scope, 'event': event.payload}),
  );

  @override
  Future<void> cancel(int id) => _local.cancel(id);

  @override
  Future<void> cancelAll() => _local.cancelAll();
}

@pragma('vm:entry-point')
Future<void> _onBackground(RemoteMessage message) async {
  final event = StoryReadyEvent.fromData(message.data);
  if (event == null) return;
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  FmlApi? api;
  try {
    await Firebase.initializeApp();
    const store = StoryPushStore();
    final binding = await store.binding();
    if (binding == null || binding.userId != event.recipientId) return;
    final device = AndroidStoryPush._();
    await device._initializeLocal();
    api = await FmlApi.readPushSession(binding.backend);
    await presentStoryReady(
      event: event,
      binding: binding,
      store: store,
      device: device,
      api: api,
    );
  } on Object {
    // Platform background execution is best effort.
  } finally {
    api?.close();
  }
}
