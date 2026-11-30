import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fml_mobile/api.dart';
import 'package:fml_mobile/models.dart';
import 'package:fml_mobile/story_push.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const data = <String, dynamic>{
  'type': 'pet_story_ready',
  'event_id': 'pet_story_ready:41:101',
  'recipient_id': '101',
  'pet_id': '7',
  'round_id': '41',
  'album_entry_id': '88',
};
final event = StoryReadyEvent.fromData(data)!;
final backend = Backend(
  'https://api.example.test',
  'https://auth.example.test',
);
const store = StoryPushStore();
final scope = StoryPushBinding(backend, 101, 'fixture-device').scope;

class _Device implements StoryPushDevice {
  bool permitted = true;
  int prompts = 0;
  int deletions = 0;
  String token = 'fixture-device';
  final shown = <int, StoryReadyEvent>{};
  int posted = 0;

  @override
  Future<bool> allowed() async => permitted;
  @override
  Future<bool> requestPermission() async {
    prompts++;
    return permitted;
  }

  @override
  Future<String?> currentToken() async => token;
  @override
  Future<void> deleteToken() async {
    deletions++;
  }

  @override
  Future<void> show(int id, StoryReadyEvent event, String scope) async {
    posted++;
    shown[id] = event;
  }

  @override
  Future<void> cancel(int id) async {
    shown.remove(id);
  }

  @override
  Future<void> cancelAll() async {
    shown.clear();
  }
}

http.Response _json(Json data, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), status);

Future<FmlApi> _client(
  List<(String, String, String)> requests, {
  int user = 101,
  int Function()? roundStatus,
  String Function()? roundKind,
  String Function()? generation,
  int Function()? activePet,
  Future<void> Function()? register,
}) async {
  final api = FmlApi(
    backend,
    onSessionExpired: () => fail('Session unexpectedly expired'),
    client: MockClient((request) async {
      final path = request.url.path;
      requests.add((request.method, path, request.body));
      if (path == '/auth/token') {
        return _json({
          'access_token': 'fixture-jwt-$user',
          'refresh_token': 'fixture-refresh',
        });
      }
      if (path == '/auth/revoke') return http.Response('', 204);
      expect(request.headers['Authorization'], 'Bearer fixture-jwt-$user');
      switch (path) {
        case '/users/me':
          return _json({
            'user_id': user,
            'username': 'Тест',
            'partner_id': 102,
            'pair_version': 8,
          });
        case '/users/fcm-token':
          if (request.method == 'POST') await register?.call();
          return http.Response('', request.method == 'DELETE' ? 204 : 200);
        case '/pet':
          expect(request.url.queryParameters['contract'], '3');
          return _json({
            'status': 'hatched',
            'pair': {'partner_id': 102, 'version': 8},
            'pet': {
              'id': activePet?.call() ?? 7,
              'balance': 40,
              'egg': {
                'progress': 2,
                'required': 2,
                'warmed_by_me': true,
                'warmed_by_partner': true,
              },
            },
          });
        case '/pet/7/rounds/41':
          final response = roundStatus?.call() ?? 200;
          if (response != 200) {
            return _json({
              'code': 'pet_round_changed',
              'error': 'unavailable',
            }, response);
          }
          return _json({
            'id': 41,
            'kind': roundKind?.call() ?? 'story',
            'content_id': 'pocket_ocean',
            'content_version': 3,
            'status': generation?.call() ?? 'ready',
            'title': 'Море в кармане',
            'result': {
              'story': {'title': 'Фонарь', 'text': 'Сохранённый текст.'},
            },
          });
        default:
          fail('Unexpected API route $path');
      }
    }),
  );
  addTearDown(api.close);
  await api.authenticate('Тест', 'FixturePassword', register: false);
  return api;
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('accepts only the addressed event shape with positive string IDs', () {
    expect(StoryReadyEvent.fromPayload(event.payload)?.roundId, 41);
    expect(
      StoryReadyEvent.fromData({...data, 'type': 'pet_your_turn'}),
      isNull,
    );
    expect(StoryReadyEvent.fromData({...data, 'event_id': 'other'}), isNull);
    expect(StoryReadyEvent.fromData({...data, 'round_id': 41}), isNull);
    expect(StoryReadyEvent.fromData({...data, 'pet_id': '-7'}), isNull);
    expect(StoryReadyEvent.fromPayload('not JSON'), isNull);
  });

  test(
    'background defers without access and shows once after authenticated ready',
    () async {
      final binding = StoryPushBinding(backend, 101, 'fixture-device');
      await store.bind(binding);
      final device = _Device();
      Future<void> present(FmlApi? api) => presentStoryReady(
        event: event,
        binding: binding,
        store: store,
        device: device,
        api: api,
      );
      await present(null);
      expect(device.shown, isEmpty);
      expect((await store.pending(binding)).single.id, event.id);

      final requests = <(String, String, String)>[];
      var status = 503;
      final api = await _client(requests, roundStatus: () => status);
      await present(api);
      expect(device.shown, isEmpty);
      expect(await store.pending(binding), hasLength(1));
      status = 200;
      await present(api);
      await present(api);
      expect(device.posted, 1);
      expect(device.shown.values.single.id, event.id);
      expect(await store.pending(binding), isEmpty);
    },
  );

  test('malformed, foreign, denied or unfinished events do not show', () async {
    final requests = <(String, String, String)>[];
    var generation = 'generating';
    final api = await _client(requests, generation: () => generation);
    final device = _Device();
    final controller = StoryPushController(
      openStory: (_, _, _) => false,
      unavailable: (_) {},
    );
    await controller.attach(api);
    controller.device = device..permitted = false;
    await controller.refresh();
    await controller.refresh();
    expect(device.prompts, 1);
    expect(requests.where((r) => r.$2 == '/users/fcm-token'), isEmpty);
    await controller.receive(event);
    expect(device.shown, isEmpty);
    device.permitted = true;
    await controller.refresh();
    final foreign = StoryReadyEvent.fromData({
      ...data,
      'event_id': 'pet_story_ready:41:102',
      'recipient_id': '102',
    })!;
    await controller.receive(foreign);
    expect(requests.where((r) => r.$2.contains('/rounds/')), isEmpty);
    await controller.receive(event);
    expect(device.shown, isEmpty);
    generation = 'ready';
    await controller.receive(event);
    expect(device.shown, hasLength(1));
  });

  test(
    'cold tap waits for session; repeated tap opens one saved story with GET',
    () async {
      final requests = <(String, String, String)>[];
      final api = await _client(requests);
      final opened = <int>[];
      final controller = StoryPushController(
        openStory: (_, home, round) {
          expect(home.pet!.id, 7);
          expect(round.result!.story!.text, 'Сохранённый текст.');
          opened.add(round.id);
          return true;
        },
        unavailable: (_) => fail('Ready story should open'),
      );
      await controller.tapped(event, scope: scope);
      expect(opened, isEmpty);
      await controller.attach(api);
      await controller.tapped(
        StoryReadyEvent.fromPayload(event.payload)!,
        scope: scope,
      );
      expect(opened, [41]);
      expect(
        requests
            .where((r) => r.$2.contains('/rounds/'))
            .map((r) => (r.$1, r.$2)),
        [('GET', '/pet/7/rounds/41')],
      );
    },
  );

  test(
    'unavailable round and changed home recover; another account stays put',
    () async {
      final requests = <(String, String, String)>[];
      var pet = 7;
      final api = await _client(
        requests,
        roundStatus: () => 409,
        activePet: () => pet,
      );
      var recoveries = 0;
      final controller = StoryPushController(
        openStory: (_, _, _) => throw StateError('Stale story opened'),
        unavailable: (_) {
          recoveries++;
        },
      );
      await controller.attach(api);
      await controller.tapped(event, scope: 'another-api');
      expect(recoveries, 0);
      await controller.tapped(event, scope: scope);
      pet = 8;
      await controller.tapped(event, scope: scope);
      expect(recoveries, 2);
      expect(requests.where((r) => r.$2.contains('/rounds/')), hasLength(1));
      final other = await _client(requests, user: 102);
      await controller.attach(other);
      await controller.tapped(event, scope: scope);
      expect(recoveries, 2);
      expect(requests.where((r) => r.$2.contains('/rounds/')), hasLength(1));
    },
  );

  test(
    'logout finishes token rotation, revokes the latest token, and clears the old binding',
    () async {
      final requests = <(String, String, String)>[];
      final rotating = Completer<void>();
      final release = Completer<void>();
      var slow = false;
      final api = await _client(
        requests,
        register: () async {
          if (slow) {
            rotating.complete();
            await release.future;
          }
        },
      );
      final device = _Device();
      final controller = StoryPushController(
        openStory: (_, _, _) => false,
        unavailable: (_) {},
      )..device = device;
      await controller.attach(api);
      final first = (await store.binding())!;
      expect(first.token, 'fixture-device');
      await store.defer(first, event);
      slow = true;
      final rotation = controller.refresh(rotatedToken: 'fixture-rotated');
      await rotating.future;
      final leaving = controller.detach(api, signOut: true);
      release.complete();
      await rotation;
      await leaving;
      expect(await store.binding(), isNull);
      expect(await store.pending(first), isEmpty);
      expect(device.deletions, 1);
      expect(requests.last.$2, '/auth/revoke');
      final revoked = requests[requests.length - 2];
      expect((revoked.$1, revoked.$2), ('DELETE', '/users/fcm-token'));
      expect(jsonDecode(revoked.$3), {'fcm_token': 'fixture-rotated'});
    },
  );
}
