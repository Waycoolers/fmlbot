import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fml_mobile/api.dart';
import 'package:fml_mobile/fml_service.dart';
import 'package:fml_mobile/models.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response jsonResponse(Object? json) => http.Response(
  jsonEncode(json),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const oldTokens = {
  'access_token': 'old-access',
  'refresh_token': 'old-refresh',
};
const newTokens = {
  'access_token': 'new-access',
  'refresh_token': 'new-refresh',
};
const account = {
  'user_id': 1,
  'username': 'Саша',
  'partner_id': 2,
  'pair_version': 5,
};

void main() {
  final backend = Backend(
    'https://example.test/api/',
    'https://example.test/login',
  );
  const storage = FlutterSecureStorage();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('concurrent 401 responses rotate the refresh token once', () async {
    var refreshes = 0;
    var oldRequests = 0;
    final twoOldRequests = Completer<void>();
    final api = FmlApi(
      backend,
      onSessionExpired: () => fail('Expected refresh to recover the session'),
      client: MockClient((request) async {
        if (request.url.path == '/login/auth/token') {
          return jsonResponse(oldTokens);
        }
        if (request.url.path == '/login/auth/refresh') {
          refreshes++;
          expect(jsonDecode(request.body), {'refresh_token': 'old-refresh'});
          return jsonResponse(newTokens);
        }
        if (request.headers['authorization'] == 'Bearer old-access') {
          if (++oldRequests == 2) twoOldRequests.complete();
          await twoOldRequests.future;
          return http.Response('unauthorized', 401);
        }
        expect(request.headers['authorization'], 'Bearer new-access');
        return request.url.path == '/api/users/me'
            ? jsonResponse(account)
            : jsonResponse(null);
      }),
    );
    addTearDown(api.close);
    await api.authenticate('Саша', 'ValidTest1', register: false);
    final (profile, items) = await (api.me(), api.dates()).wait;
    expect(profile.username, 'Саша');
    expect(items, isEmpty);
    expect(refreshes, 1);
    expect(await storage.read(key: backend.sessionKey), 'new-refresh');
  });

  test('a rejected refresh clears the stored session', () async {
    await storage.write(key: backend.sessionKey, value: 'expired');
    var expired = false;
    final api = FmlApi(
      backend,
      onSessionExpired: () => expired = true,
      client: MockClient((request) async {
        expect(request.url.path, '/login/auth/refresh');
        return http.Response('expired', 401);
      }),
    );
    addTearDown(api.close);
    expect(await api.restore(), isFalse);
    expect(expired, isTrue);
    expect(await storage.read(key: backend.sessionKey), isNull);
  });

  test('avatar updates use JWT and upload and retrieve image bytes', () async {
    final photo = Uint8List.fromList([0xff, 0xd8, 0xff, 0xd9]);
    final url = '/users/1/avatar/${'ab' * 32}';
    var choice = <String, Object?>{'kind': 'initials'};
    final api = FmlApi(
      backend,
      onSessionExpired: () => fail('Unexpected expiry'),
      client: MockClient((request) async {
        if (request.url.path == '/login/auth/token') {
          return jsonResponse(oldTokens);
        }
        expect(request.headers['authorization'], 'Bearer old-access');
        switch ((request.method, request.url.path)) {
          case ('PATCH', '/api/users/me/avatar'):
            choice = (jsonDecode(request.body) as Json).cast<String, Object?>();
          case ('PUT', '/api/users/me/avatar'):
            expect(request.headers['content-type'], 'image/jpeg');
            expect(request.bodyBytes, photo);
            choice = {'kind': 'upload', 'url': url};
          case ('GET', '/api/users/me'):
            break;
          case ('GET', final path) when path == '/api$url':
            expect(choice['url'], url);
            expect(request.headers['accept'], 'image/jpeg');
            return http.Response.bytes(
              photo,
              200,
              headers: {'content-type': 'image/jpeg'},
            );
          default:
            fail('Unexpected avatar request ${request.method} ${request.url}');
        }
        return jsonResponse({...account, 'avatar': choice});
      }),
    );
    addTearDown(api.close);
    await api.authenticate('Саша', 'ValidTest1', register: false);
    expect(
      (await api.chooseAvatar(AvatarPreset.fox)).avatar.preset,
      AvatarPreset.fox,
    );
    expect((await api.uploadAvatar(photo, 'image/jpeg')).avatar.url, url);
    expect(await api.avatarImage((await api.me()).avatar.url!), photo);
    expect(
      await api.avatarImage('https://another.example.test/avatar.jpg'),
      isNull,
    );
    final reset = (await api.chooseAvatar(null)).avatar;
    expect(reset.preset, isNull);
    expect(reset.url, isNull);
  });

  for (final status in [200, 401]) {
    test(
      'late lookup response $status cannot send an invite as another user',
      () async {
        final lookupStarted = Completer<void>();
        final reply = Completer<http.Response>();
        final newSessionRequests = <String>[];
        final api = FmlApi(
          backend,
          onSessionExpired: () => fail('Unexpected expiry'),
          client: MockClient((request) async {
            if (request.url.path == '/login/auth/token') {
              final username = (jsonDecode(request.body) as Json)['username'];
              return jsonResponse(username == 'Саша' ? oldTokens : newTokens);
            }
            if (request.url.path == '/login/auth/revoke') {
              return http.Response('', 204);
            }
            if (request.headers['authorization'] == 'Bearer old-access') {
              expect(request.url.pathSegments.last, 'Женя');
              lookupStarted.complete();
              return reply.future;
            }
            newSessionRequests.add(request.url.path);
            return request.method == 'GET'
                ? jsonResponse({'user_id': 42, 'username': 'Женя'})
                : http.Response('', 204);
          }),
        );
        addTearDown(api.close);

        await api.authenticate('Саша', 'ValidTest1', register: false);
        final invite = expectLater(
          api.invite('Женя'),
          throwsA(isA<AppError>()),
        );
        await lookupStarted.future;
        await api.signOut();
        await api.authenticate('Миша', 'ValidTest1', register: false);
        reply.complete(
          status == 200
              ? jsonResponse({'user_id': 42, 'username': 'Женя'})
              : http.Response('unauthorized', 401),
        );
        await invite;
        expect(newSessionRequests, isEmpty);
        expect(await storage.read(key: backend.sessionKey), 'new-refresh');
      },
    );
  }

  test(
    'dates keep the original calendar day and shared writes carry pair version',
    () async {
      const path = '/api/important_dates';
      final date = DateTime(2020, 2, 29);
      final api = FmlApi(
        backend,
        onSessionExpired: () => fail('Unexpected expiry'),
        client: MockClient((request) async {
          if (request.url.path == '/login/register') {
            return jsonResponse(oldTokens);
          }
          expect(request.url.path, path);
          if (request.method == 'POST') {
            expect(jsonDecode(request.body), {
              'title': 'Встреча',
              'date': '2020-02-29T00:00:00.000Z',
              'notify_before_days': 3,
              'is_active': true,
              'is_shared': true,
              'expected_pair_version': 5,
            });
            return jsonResponse({});
          }
          return jsonResponse([
            {
              'id': 9,
              'title': 'Встреча',
              'user_id': {'Int64': 1, 'Valid': true},
              'partner_id': {'Int64': 2, 'Valid': true},
              'date': '2020-02-29T00:00:00+03:00',
              'is_active': true,
              'notify_before_days': 3,
            },
          ]);
        }),
      );
      addTearDown(api.close);
      await api.authenticate('Саша', 'ValidTest1', register: true);
      await api.addDate(
        DateDraft(title: 'Встреча', date: date, notifyBefore: 3, shared: true),
        Profile.fromJson(account),
      );
      final item = (await api.dates()).single;
      expect(item.date, date);
      expect(item.shared, isTrue);
      expect(item.ownerId, 1);
    },
  );

  test(
    'plan changes carry the current revision and serialize instants in UTC',
    () async {
      final start = DateTime(2027, 2, 11, 19);
      final api = FmlApi(
        backend,
        onSessionExpired: () => fail('Unexpected expiry'),
        client: MockClient((request) async {
          if (request.url.path == '/login/auth/token') {
            return jsonResponse(oldTokens);
          }
          expect(request.method, 'PATCH');
          expect(request.url.path, '/api/plans/5');
          expect(jsonDecode(request.body), {
            'action': 'reschedule',
            'revision': 3,
            'starts_at': start.toUtc().toIso8601String(),
          });
          return jsonResponse({});
        }),
      );
      addTearDown(api.close);
      await api.authenticate('Саша', 'ValidTest1', register: false);
      await api.changePlan(
        CouplePlan(
          id: 5,
          proposedBy: 2,
          revision: 3,
          status: PlanStatus.pending,
          startsAt: start.subtract(const Duration(days: 1)),
          card: const PlanCard(
            title: 'Пикник',
            duration: 30,
            cost: 'Бесплатно',
            preparation: 'Взять плед',
            steps: ['Выбрать парк', 'Прогуляться'],
            backup: 'Поужинать дома',
          ),
        ),
        PlanAction.reschedule,
        startsAt: start,
      );
    },
  );
}
