import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'fml_service.dart';
import 'models.dart';
import 'pet_models.dart';

class StoryReadyEvent {
  const StoryReadyEvent._(
    this.id,
    this.recipientId,
    this.petId,
    this.roundId,
    this.albumEntryId,
  );

  static const type = 'pet_story_ready';
  static const title = 'Сказка готова';

  final String id;
  final int recipientId;
  final int petId;
  final int roundId;
  final int albumEntryId;

  static StoryReadyEvent? fromData(Map<String, dynamic> data) {
    if (data['type'] != type) return null;
    int? positive(String key) {
      final value = data[key];
      final number = value is String ? int.tryParse(value) : null;
      return number != null && number > 0 && '$number' == value ? number : null;
    }

    final user = positive('recipient_id');
    final pet = positive('pet_id');
    final round = positive('round_id');
    final entry = positive('album_entry_id');
    final id = '$type:$round:$user';
    if (user == null ||
        pet == null ||
        round == null ||
        entry == null ||
        data['event_id'] != id) {
      return null;
    }
    return StoryReadyEvent._(id, user, pet, round, entry);
  }

  static StoryReadyEvent? fromPayload(String? payload) {
    if (payload == null) return null;
    try {
      final data = jsonDecode(payload);
      return data is Json ? fromData(data) : null;
    } on FormatException {
      return null;
    }
  }

  String get payload => jsonEncode({
    'type': type,
    'event_id': id,
    'recipient_id': '$recipientId',
    'pet_id': '$petId',
    'round_id': '$roundId',
    'album_entry_id': '$albumEntryId',
  });
}

class StoryPushBinding {
  StoryPushBinding(this.backend, this.userId, this.token, {String? epoch})
    : epoch =
          epoch ??
          '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 31)}';

  factory StoryPushBinding.fromJson(Json json) => StoryPushBinding(
    Backend(json['api'] as String, json['auth'] as String),
    json['user'] as int,
    json['token'] as String,
    epoch: json['epoch'] as String,
  );

  final Backend backend;
  final int userId;
  final String token;
  final String epoch;

  String get scope => _scope(backend, userId);

  bool matches(Backend candidate, int user) =>
      backend.sessionKey == candidate.sessionKey && userId == user;

  Json toJson() => {
    'api': backend.api.toString(),
    'auth': backend.auth.toString(),
    'user': userId,
    'token': token,
    'epoch': epoch,
  };
}

String _scope(Backend backend, int user) =>
    base64Url.encode(utf8.encode('${backend.api}|$user'));

abstract interface class StoryPushDevice {
  Future<bool> allowed();
  Future<bool> requestPermission();
  Future<String?> currentToken();
  Future<void> deleteToken();
  Future<void> show(int id, StoryReadyEvent event, String scope);
  Future<void> cancel(int id);
  Future<void> cancelAll();
}

class StoryPushStore {
  const StoryPushStore({
    FlutterSecureStorage storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(storageNamespace: 'fml_story_push'),
    ),
  }) : _storage = storage;

  final FlutterSecureStorage _storage;
  static const _binding = 'story.push.binding';
  static const _asked = 'story.push.asked';
  String _pending(StoryPushBinding binding) =>
      'story.pending.${binding.epoch}.';
  String _shown(String scope, String event) => 'story.shown.$scope.$event';
  String _opened(String scope, String event) => 'story.opened.$scope.$event';

  Future<StoryPushBinding?> binding() async {
    final raw = await _storage.read(key: _binding);
    if (raw == null) return null;
    try {
      return StoryPushBinding.fromJson(jsonDecode(raw) as Json);
    } on Object {
      return null;
    }
  }

  Future<void> bind(StoryPushBinding binding) =>
      _storage.write(key: _binding, value: jsonEncode(binding.toJson()));

  Future<bool> isActive(StoryPushBinding binding) async =>
      (await this.binding())?.epoch == binding.epoch;

  Future<void> unbind(StoryPushBinding binding) async {
    if (await isActive(binding)) await _storage.delete(key: _binding);
    final prefix = _pending(binding);
    for (final key in (await _storage.readAll()).keys.where(
      (key) => key.startsWith(prefix),
    )) {
      await _storage.delete(key: key);
    }
  }

  Future<bool> firstPermissionRequest() async {
    if (await _storage.containsKey(key: _asked)) return false;
    await _storage.write(key: _asked, value: '1');
    return true;
  }

  Future<void> defer(StoryPushBinding binding, StoryReadyEvent event) async {
    if (await isActive(binding)) {
      final key = '${_pending(binding)}${event.id}';
      await _storage.write(key: key, value: event.payload);
      if (!await isActive(binding)) await _storage.delete(key: key);
    }
  }

  Future<void> clearPending(StoryPushBinding binding, StoryReadyEvent event) =>
      _storage.delete(key: '${_pending(binding)}${event.id}');

  Future<List<StoryReadyEvent>> pending(StoryPushBinding binding) async {
    final prefix = _pending(binding);
    return [
      for (final entry in (await _storage.readAll()).entries)
        if (entry.key.startsWith(prefix))
          if (StoryReadyEvent.fromPayload(entry.value)
              case final StoryReadyEvent event)
            event,
    ];
  }

  Future<bool> wasShown(StoryPushBinding binding, StoryReadyEvent event) =>
      _storage.containsKey(key: _shown(binding.scope, event.id));

  Future<void> markShown(StoryPushBinding binding, StoryReadyEvent event) =>
      _storage.write(key: _shown(binding.scope, event.id), value: '1');

  Future<bool> wasOpened(String scope, StoryReadyEvent event) =>
      _storage.containsKey(key: _opened(scope, event.id));

  Future<void> markOpened(String scope, StoryReadyEvent event) =>
      _storage.write(key: _opened(scope, event.id), value: '1');
}

bool _retryable(AppError error) =>
    error.status == null ||
    error.status == 401 ||
    error.status == 429 ||
    error.status! >= 500;

bool _ready(PetRound round, StoryReadyEvent event) =>
    round.id == event.roundId &&
    round.game == PetGame.story &&
    round.status == PetRoundStatus.ready &&
    round.result?.story != null;

int _notificationId(StoryPushBinding binding, StoryReadyEvent event) =>
    '${binding.scope}:${event.id}'.codeUnits.fold(
      17,
      (hash, unit) => (31 * hash + unit) & 0x7fffffff,
    );

Future<void> presentStoryReady({
  required StoryReadyEvent event,
  required StoryPushBinding binding,
  required StoryPushStore store,
  required StoryPushDevice device,
  required FmlApi? api,
}) async {
  if (binding.userId != event.recipientId ||
      !await store.isActive(binding) ||
      !await device.allowed()) {
    return;
  }
  if (await store.wasShown(binding, event) ||
      await store.wasOpened(binding.scope, event)) {
    await store.clearPending(binding, event);
    return;
  }
  if (api == null) {
    await store.defer(binding, event);
    return;
  }
  try {
    final me = await api.me();
    if (me.id == event.recipientId && me.isPaired) {
      final round = await api.petRound(event.petId, event.roundId);
      if (_ready(round, event) &&
          await store.isActive(binding) &&
          !await store.wasShown(binding, event) &&
          !await store.wasOpened(binding.scope, event) &&
          await device.allowed()) {
        final id = _notificationId(binding, event);
        // A simultaneous delivery in another isolate updates the same tray entry.
        await device.show(id, event, binding.scope);
        if (await store.isActive(binding)) {
          await store.markShown(binding, event);
        } else {
          await device.cancel(id);
        }
      }
    }
    await store.clearPending(binding, event);
  } on AppError catch (error) {
    if (_retryable(error)) {
      await store.defer(binding, event);
    } else {
      await store.clearPending(binding, event);
    }
  }
}

class StoryPushController {
  StoryPushController({
    required this.openStory,
    required this.unavailable,
    this.store = const StoryPushStore(),
  });

  final bool Function(FmlApi, PetState, PetRound) openStory;
  final void Function(FmlApi) unavailable;
  final StoryPushStore store;
  StoryPushDevice? device;
  FmlApi? _active;
  ({StoryReadyEvent event, String scope})? _tap;
  bool _opening = false;
  Future<void> _registrations = Future.value();
  Future<void> _deliveries = Future.value();

  Future<void> attach(FmlApi api) async {
    _active = api;
    await openPending();
    await refresh();
  }

  Future<void> refresh({String? rotatedToken}) {
    final api = _active;
    final device = this.device;
    if (api == null || device == null) return Future.value();
    return _registrations = _registrations.then((_) async {
      if (!identical(_active, api)) return;
      try {
        final me = await api.me();
        if (!identical(_active, api)) return;
        var previous = await store.binding();
        if (previous != null && !previous.matches(api.backend, me.id)) {
          await store.unbind(previous);
          await device.cancelAll();
          previous = null;
        }
        var allowed = await device.allowed();
        if (!allowed && await store.firstPermissionRequest()) {
          allowed = await device.requestPermission();
        }
        if (!identical(_active, api)) return;
        if (!allowed) {
          if (previous != null) {
            await store.unbind(previous);
            await device.cancelAll();
            try {
              await api.revokeDeviceToken(previous.token);
            } finally {
              await device.deleteToken();
            }
          }
          return;
        }
        final token = rotatedToken ?? await device.currentToken();
        if (token == null || token.isEmpty || !identical(_active, api)) return;
        if (rotatedToken == null || previous?.token != token) {
          await api.registerDeviceToken(token);
        }
        if (!identical(_active, api)) return;
        final binding = StoryPushBinding(
          api.backend,
          me.id,
          token,
          epoch: previous?.epoch,
        );
        await store.bind(binding);
        for (final event in await store.pending(binding)) {
          unawaited(receive(event));
        }
      } on Object {
        // Session and album remain usable while the messaging transport is unavailable.
      }
    });
  }

  Future<void> receive(StoryReadyEvent event) {
    final api = _active;
    final device = this.device;
    if (api == null || device == null) return Future.value();
    return _deliveries = _deliveries.then((_) async {
      if (!identical(_active, api)) return;
      try {
        final binding = await store.binding();
        if (binding == null ||
            binding.backend.sessionKey != api.backend.sessionKey) {
          return;
        }
        await presentStoryReady(
          event: event,
          binding: binding,
          store: store,
          device: device,
          api: api,
        );
      } on Object {
        // Native notification failures are isolated from the signed-in client.
      }
    });
  }

  Future<void> tapped(StoryReadyEvent event, {required String scope}) {
    _tap = (event: event, scope: scope);
    return openPending();
  }

  Future<void> openPending() async {
    final api = _active;
    final tap = _tap;
    if (api == null || tap == null || _opening) return;
    final event = tap.event;
    _opening = true;
    var handled = false;
    try {
      final me = await api.me();
      if (!identical(_active, api)) return;
      final scope = _scope(api.backend, me.id);
      if (me.id != event.recipientId ||
          scope != tap.scope ||
          await store.wasOpened(scope, event)) {
        handled = true;
        return;
      }
      final home = await api.petState();
      if (!identical(_active, api)) return;
      final pair = home.pair;
      if (!me.isPaired ||
          home.pet?.id != event.petId ||
          pair?.partnerId != me.partnerId ||
          pair?.version != me.pairVersion) {
        unavailable(api);
        handled = true;
        return;
      }
      final round = await api.petRound(event.petId, event.roundId);
      if (!identical(_active, api)) return;
      if (!_ready(round, event)) {
        unavailable(api);
        handled = true;
      } else if (openStory(api, home, round)) {
        handled = true;
        await store.markOpened(scope, event);
      }
    } on AppError catch (error) {
      if (!_retryable(error) && identical(_active, api)) {
        unavailable(api);
        handled = true;
      }
    } on Object {
      // Unexpected platform failures must not navigate to a story.
    } finally {
      _opening = false;
      if (handled && _tap == tap) _tap = null;
      if (_tap != null && _tap != tap) unawaited(openPending());
    }
  }

  Future<void> detach(FmlApi api, {bool signOut = false}) {
    if (identical(_active, api)) _active = null;
    _tap = null;
    return _registrations = _registrations.then((_) async {
      StoryPushBinding? previous;
      try {
        final binding = await store.binding();
        if (binding != null &&
            binding.backend.sessionKey == api.backend.sessionKey) {
          previous = binding;
          await store.unbind(binding);
          await device?.cancelAll();
        }
      } on Object {
        // Account switching still invalidates the foreground session.
      }
      try {
        if (signOut) await api.signOut(deviceToken: previous?.token);
      } finally {
        try {
          await device?.deleteToken();
        } on Object {
          // A stale token cannot authorize another account's story.
        }
      }
    });
  }
}
