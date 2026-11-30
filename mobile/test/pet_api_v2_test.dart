import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fml_mobile/api.dart';
import 'package:fml_mobile/models.dart';
import 'package:fml_mobile/pet_game_page.dart';
import 'package:fml_mobile/pet_idle.dart';
import 'package:fml_mobile/pet_memories.dart';
import 'package:fml_mobile/pet_models.dart';
import 'package:fml_mobile/pet_page.dart';
import 'package:fml_mobile/pet_visual.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _pair = {'partner_id': 102, 'version': 7};
const _offer = {
  'kind': 'story',
  'title': 'Ночная доставка',
  'content_id': 'night_delivery',
  'content_version': 2,
  'day': '2026-11-29',
  'available': true,
};
final _cards = [
  for (final id in ['hero', 'problem', 'finale'])
    {
      'id': id,
      'text': 'Деталь $id',
      'options': [
        {'id': 'idea', 'label': 'Подсказка $id'},
      ],
    },
];

Json _round({bool ready = false}) => {
  ..._offer,
  'day': '2026-11-28',
  'id': 41,
  'status': ready ? 'ready' : 'open',
  'current_turn': ready ? null : 2,
  'can_play': !ready,
  'cards': _cards,
  'moves': [
    {'turn': 1, 'by_me': false},
  ],
  if (ready)
    'result': {
      'story': {'title': 'Сказка готова', 'text': 'Один общий текст для пары.'},
    },
};

Json _state({
  Json? round,
  Json pair = _pair,
  PetAge age = PetAge.grown,
  bool seen = true,
}) => {
  'status': 'hatched',
  'pair': pair,
  'pet': {
    'id': 7,
    'balance': 120,
    'egg': {
      'required': 2,
      'progress': 2,
      'warmed_by_me': true,
      'warmed_by_partner': true,
    },
    'hatch': {
      'species': 'fox',
      'appearance': 'purple_fox',
      'name': 'Искра',
      'seen': seen,
    },
    'shop': [
      {'id': 'ball', 'price': 120, 'can_buy': true, 'purchased': false},
    ],
    'home': {
      'day': '2026-11-29',
      'resets_at': '2026-11-30T00:00:00+03:00',
      'care': {
        'stroked_by_me': false,
        'stroked_by_partner': true,
        'completed': false,
      },
      'growth': {
        'age': age.name,
        'activities': {'done': 3, 'required': 8},
        'care_days': {'done': 2, 'required': 5},
      },
      'offers': [_offer],
      'rounds': [_round()],
      'shelf': [],
      'map': 'fragment',
      'decks': [
        {
          'id': 'close_talk',
          'title': 'Близость и доверие',
          'min_age': 'adult',
          'adult_only': true,
          'available': false,
        },
      ],
    },
  },
  'round': ?round,
};

http.Response _response(Object value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<FmlApi> _api(
  Future<http.Response> Function(http.Request) handler,
) async {
  FlutterSecureStorage.setMockInitialValues({});
  final api = FmlApi(
    Backend('https://example.test/api', 'https://example.test/login'),
    onSessionExpired: () => fail('Unexpected session expiry'),
    client: MockClient((request) async {
      if (request.url.path == '/login/auth/token') {
        return _response({
          'access_token': 'access',
          'refresh_token': 'refresh',
        });
      }
      expect(request.headers['Authorization'], 'Bearer access');
      return handler(request);
    }),
  );
  addTearDown(api.close);
  await api.authenticate('Тест', 'ValidTest1', register: false);
  return api;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'a server generation failure retries and reads the same single album story',
    (tester) async {
      var retries = 0;
      var generated = false;
      Json responseRound() => {
        ..._round(ready: generated),
        'status': generated
            ? 'ready'
            : retries == 0
            ? 'generation_failed'
            : 'generating',
        'can_retry_generation': !generated && retries == 0,
        'can_play': false,
        'current_turn': null,
      };
      final api = await _api((request) async {
        switch (request.url.path) {
          case '/api/pet':
            return _response(_state());
          case '/api/pet/7/rounds/41':
            expect(request.method, 'GET');
            return _response(responseRound());
          case '/api/pet/7/rounds/41/generation/retry':
            expect(request.method, 'POST');
            expect(jsonDecode(request.body), {'pair': _pair});
            retries++;
            return _response(_state(round: responseRound()));
          case '/api/pet/7/album':
            return _response({
              'entries': [
                {
                  'id': 88,
                  'kind': 'story',
                  'content_id': 'night_delivery',
                  'title': 'Сказка готова',
                  'text': 'Один общий текст для пары.',
                  'occurred_at': '2026-11-29T09:00:00+03:00',
                  'round_id': 41,
                },
              ],
            });
          default:
            fail('Unexpected request ${request.url.path}');
        }
      });
      await tester.pumpWidget(
        MaterialApp(
          home: PetGamePage(
            service: api,
            state: PetState.fromJson(_state()),
            game: PetGame.story,
            roundId: 41,
            changed: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Повторить генерацию'));
      await tester.pump();
      expect(retries, 1);
      generated = true;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Один общий текст для пары.'), findsOneWidget);
      await tester.tap(find.text('Открыть в альбоме'));
      await tester.pumpAndSettle();
      expect(find.text('Один общий текст для пары.'), findsOneWidget);
      expect(retries, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'both sessions paint the loaded fox through hatching, growth and restart',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final seen = <String>{};
      final assets = PlatformAssetBundle();
      var age = PetAge.baby;

      FmlApi client(String viewer, int partner) {
        final pair = {'partner_id': partner, 'version': 7};
        final origin = 'https://$viewer.example.test';
        final tokens = {
          'access_token': 'access-$viewer',
          'refresh_token': 'refresh-$viewer',
        };
        final api = FmlApi(
          Backend(origin, origin),
          onSessionExpired: () => fail('Unexpected session expiry'),
          client: MockClient((request) async {
            switch (request.url.path) {
              case '/auth/token':
                return _response(tokens);
              case '/auth/refresh':
                expect(jsonDecode(request.body), {
                  'refresh_token': 'refresh-$viewer',
                });
                return _response(tokens);
            }
            expect(request.headers['Authorization'], 'Bearer access-$viewer');
            if (request.url.path == '/pet/7/hatch-seen') {
              expect(request.method, 'POST');
              expect(jsonDecode(request.body), {'pair': pair});
              seen.add(viewer);
            } else {
              expect(request.method, 'GET');
              expect(request.url.path, '/pet');
            }
            return _response(
              _state(pair: pair, seen: seen.contains(viewer), age: age),
            );
          }),
        );
        addTearDown(api.close);
        return api;
      }

      Widget app(Widget home, {bool reduceMotion = false}) => MaterialApp(
        builder: (context, child) => DefaultAssetBundle(
          bundle: assets,
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(devicePixelRatio: 4, disableAnimations: reduceMotion),
            child: child!,
          ),
        ),
        home: home,
      );

      Widget rooms(FmlApi first, FmlApi second, {bool reduceMotion = false}) =>
          app(
            Row(
              children: [
                Expanded(child: PetPage(service: first)),
                Expanded(child: PetPage(service: second)),
              ],
            ),
            reduceMotion: reduceMotion,
          );

      Finder portrait(PetAge age) => find.byWidgetPredicate(
        (widget) => widget is IdlePetPortrait && widget.age == age,
      );
      void expectPainted(PetAge age) {
        final paint = find.descendant(
          of: portrait(age),
          matching: find.byType(CustomPaint),
        );
        expect(paint, findsNWidgets(2));
        for (var i = 0; i < 2; i++) {
          expect(tester.getSize(paint.at(i)).shortestSide, greaterThan(0));
        }
      }

      // Decode the assets before the first room frame under the test clock.
      // At DPR 4 both rooms request sprites at the 768 px maximum.
      const preload = ValueKey('preload');
      await tester.pumpWidget(app(const SizedBox.shrink(key: preload)));
      final scene = tester.element(find.byKey(preload));
      await tester.runAsync(() async {
        for (final age in PetAge.values) {
          await precacheImage(
            ResizeImage(AssetImage(petAsset('fox_${age.name}')), width: 768),
            scene,
            onError: (error, _) => fail('Could not decode $age sprite: $error'),
          ).timeout(const Duration(seconds: 5));
        }
      });

      var first = client('first', 102);
      var second = client('second', 101);
      await first.authenticate('First', 'ValidTest1', register: false);
      await second.authenticate('Second', 'ValidTest2', register: false);
      await tester.pumpWidget(rooms(first, second));
      await tester.pumpAndSettle();
      final watch = find.text('Посмотреть вылупление');
      expect(watch, findsNWidgets(2));
      await tester.tap(watch.first);
      await tester.tap(watch.last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 680));
      final reveal = find.descendant(
        of: find.byKey(const ValueKey(PetAge.baby)),
        matching: find.byWidgetPredicate(
          (widget) => widget is RawImage && widget.image != null,
        ),
      );
      expect(reveal, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        expect(tester.getSize(reveal.at(i)).shortestSide, greaterThan(0));
      }
      await tester.pumpAndSettle();
      expect(seen, {'first', 'second'});
      expectPainted(PetAge.baby);

      Future<void> restartRooms() async {
        await tester.pumpWidget(const SizedBox.shrink());
        first.close();
        second.close();
        first = client('first', 102);
        second = client('second', 101);
        expect(await first.restore(), isTrue);
        expect(await second.restore(), isTrue);
        await tester.pumpWidget(rooms(first, second));
        await tester.pumpAndSettle();
        expect(watch, findsNothing);
        expectPainted(age);
      }

      await restartRooms();
      for (final next in [PetAge.grown, PetAge.adult]) {
        final previous = age;
        age = next;
        await tester.pump(const Duration(seconds: 6));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 140));
        expectPainted(previous);
        expectPainted(next);
        await tester.pumpAndSettle();
        expect(portrait(previous), findsNothing);
        await restartRooms();
      }

      await tester.pumpWidget(rooms(first, second, reduceMotion: true));
      await tester.pumpAndSettle();
      expect(find.byType(IdlePetPortrait), findsNothing);
      final still = find.descendant(
        of: find.byKey(const ValueKey(PetAge.adult)),
        matching: find.byWidgetPredicate(
          (widget) => widget is RawImage && widget.image != null,
        ),
      );
      expect(still, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        expect(tester.getSize(still.at(i)).shortestSide, greaterThan(0));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'story day keeps the stroke and gates legacy care until midnight',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final midnight = DateTime.parse('2026-11-30T00:00:00+03:00');
      var now = midnight.subtract(const Duration(seconds: 1));
      var stars = 0;
      bool? legacyCareActive;
      var stroked = false;
      var careRequests = 0;

      final api = await _api((request) async {
        final beforeMidnight = now.isBefore(midnight);
        final day = beforeMidnight ? '2026-11-29' : '2026-11-30';
        switch (request.url.path) {
          case '/api/pet':
            expect(request.method, 'GET');
          case '/api/pet/7/stroke':
            expect(request.method, 'POST');
            expect(jsonDecode(request.body), {'pair': _pair, 'day': day});
            stroked = true;
          case '/api/pet/7/care':
            expect(request.method, 'POST');
            expect(beforeMidnight, isTrue);
            expect(jsonDecode(request.body), {
              'pair': _pair,
              'day': day,
              'action': 'play',
            });
            careRequests++;
            stars += 5;
          default:
            fail('Unexpected endpoint ${request.url.path}');
        }

        final state = _state();
        final pet = state['pet'] as Json;
        final home = pet['home'] as Json;
        final resetsAt =
            (beforeMidnight ? midnight : midnight.add(const Duration(days: 1)))
                .toIso8601String();
        home['day'] = day;
        home['resets_at'] = resetsAt;
        home['care'] = {'stroked_by_me': beforeMidnight && stroked};
        if (legacyCareActive case final bool active) {
          home['legacy_care_active'] = active;
        }
        pet['care'] = {
          'day': day,
          'resets_at': resetsAt,
          'my_actions': [
            if (beforeMidnight && stars > 0) 'feed',
            if (beforeMidnight && careRequests > 0) 'play',
          ],
          'partner_actions': [],
          'action_reward': 5,
          'bonus_reward': 10,
          'bonus_awarded': false,
          'stars_earned': beforeMidnight ? stars : 0,
          'daily_max': 40,
        };
        return _response(state);
      });

      await tester.pumpWidget(MaterialApp(home: PetPage(service: api)));
      await tester.pumpAndSettle();
      final oldCare = find.text('Уход сегодня');
      final stroke = find.byKey(const ValueKey('pet-stroke-target'));
      expect(find.text('Сказка на ночь'), findsWidgets);
      expect(find.text('Проведи по лисёнку'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Погладить'), findsNothing);
      expect(oldCare, findsNothing);
      expect(find.text('+5 ★'), findsNothing);
      final trace = tester.getRect(stroke);
      await tester.dragFrom(
        Offset(trace.center.dx, trace.top + trace.height * 0.7),
        const Offset(45, 0),
      );
      await tester.pumpAndSettle();
      expect(stroked, isTrue);
      expect(find.text('Поглажено сегодня'), findsOneWidget);

      Future<void> poll() async {
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
      }

      legacyCareActive = true;
      await poll();
      expect(oldCare, findsOneWidget);

      legacyCareActive = false;
      stars = 5;
      await poll();
      expect(oldCare, findsNothing);
      expect(find.text('+5 ★'), findsNothing);

      legacyCareActive = null;
      await poll();
      expect(oldCare, findsOneWidget);
      expect(find.text('+5 ★'), findsWidgets);
      final play = find.text('Поиграть');
      await tester.ensureVisible(play);
      await tester.tap(play);
      await tester.pumpAndSettle();
      expect(careRequests, 1);
      expect(find.text('10/40 ★'), findsOneWidget);

      now = midnight;
      await poll();
      expect(oldCare, findsNothing);
      expect(find.text('+5 ★'), findsNothing);
      expect(stroke, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'the authenticated client uses the server day and round identifiers',
    () async {
      final requests = <(String, String, Json)>[];
      final api = await _api((request) async {
        final path = request.url.path.replaceFirst('/api', '');
        requests.add((
          request.method,
          path,
          request.body.isEmpty ? {} : jsonDecode(request.body) as Json,
        ));
        if (path == '/pet/7/album') {
          expect(request.url.queryParameters['before'], '88');
          return _response({'entries': [], 'next_before': 12});
        }
        if (request.method == 'GET' && path == '/pet/7/rounds/41') {
          return _response(_round());
        }
        expect(request.url.queryParameters['contract'], '3');
        return _response(_state(round: _round()));
      });
      final state = await api.petState();
      final pair = state.pair!;
      final home = state.pet!.home!;
      expect(home.age, PetAge.grown);
      expect(home.decks.single.available, isFalse);
      expect(state.pet!.shop.single.price, 120);
      await api.strokePet(pair, 7, home.day);
      await api.restPet(pair, 7);
      await api.startPetRound(pair, 7, home.offers.single);
      final round = await api.petRound(7, 41);
      await api.playPetRound(pair, 7, round, [
        const PetAnswer('hero', text: 'Лис'),
        const PetAnswer('problem', optionId: 'idea'),
        const PetAnswer('finale', optionId: 'idea'),
      ]);
      await api.retryPetStory(pair, 7, 41);
      expect((await api.petAlbum(7, before: 88)).nextBefore, 12);
      await api.setPetShelf(pair, 7, 88, true);
      final dinner = PetMission.fromJson({
        'type': 'dinner',
        'variant_id': 'garden_v1',
        'day': home.day,
        'current_turn': 2,
        'can_play': true,
        'turns': [],
        'completed': false,
      });
      await api.playPetMission(pair, 7, dinner, {
        'topping_ingredient_id': 'dill',
      });
      expect(requests.map((request) => '${request.$1} ${request.$2}'), [
        'GET /pet',
        'POST /pet/7/stroke',
        'POST /pet/7/rest',
        'POST /pet/7/rounds',
        'GET /pet/7/rounds/41',
        'POST /pet/7/rounds/41/turns',
        'POST /pet/7/rounds/41/generation/retry',
        'GET /pet/7/album',
        'PATCH /pet/7/shelf/88',
        'POST /pet/7/mission/turns',
      ]);
      expect(requests[1].$3, {'pair': _pair, 'day': '2026-11-29'});
      expect(requests[2].$3, {'pair': _pair});
      expect(requests[3].$3, {
        'pair': _pair,
        'kind': 'story',
        'content_id': 'night_delivery',
        'content_version': 2,
        'day': '2026-11-29',
      });
      expect(requests[5].$3, {
        'pair': _pair,
        'turn': 2,
        'answers': [
          {'card_id': 'hero', 'text': 'Лис'},
          {'card_id': 'problem', 'option_id': 'idea'},
          {'card_id': 'finale', 'option_id': 'idea'},
        ],
      });
      expect(requests[8].$3, {'pair': _pair, 'on_shelf': true});
      expect(requests.last.$3, {
        'pair': _pair,
        'day': '2026-11-29',
        'turn': 2,
        'variant_id': 'garden_v1',
        'answer': {'topping_ingredient_id': 'dill'},
      });
    },
  );

  testWidgets(
    'a stale story refresh preserves three answers when the turn is still available',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final submitted = <Json>[];
      var reads = 0;
      var waiting = true;
      final api = await _api((request) async {
        final path = request.url.path;
        if (path == '/api/pet') return _response(_state());
        if (path == '/api/pet/7/rounds/41') {
          reads++;
          if (waiting) {
            return _response({
              ..._round(),
              'can_play': false,
              'cards': [],
              'moves': [
                {'turn': 1, 'by_me': true},
              ],
            });
          }
          return _response(_round(ready: submitted.length == 2));
        }
        expect(path, '/api/pet/7/rounds/41/turns');
        submitted.add(jsonDecode(request.body) as Json);
        return submitted.length == 1
            ? _response({
                'code': 'mission_turn_unavailable',
                'error': 'mission turn unavailable',
              }, 409)
            : _response(_state(round: _round(ready: true)));
      });
      await tester.pumpWidget(
        MaterialApp(
          home: PetGamePage(
            service: api,
            state: PetState.fromJson(_state()),
            game: PetGame.story,
            roundId: 41,
            changed: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ждём партнёра'), findsWidgets);
      expect(find.byType(TextField), findsNothing);
      expect(tester.takeException(), isNull);
      final refresh = find.text('Обновить');
      await tester.ensureVisible(refresh);
      await tester.pumpAndSettle();
      waiting = false;
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      final readsBeforeSubmit = reads;
      final ids = ['hero', 'problem', 'finale'];
      for (final id in ids) {
        final field = find.byKey(ValueKey('pet-story-$id'));
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.enterText(field, 'Ответ $id');
      }
      final send = find.text('Передать свои детали');
      await tester.ensureVisible(send);
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(reads, greaterThan(readsBeforeSubmit));
      for (final id in ids) {
        expect(
          tester
              .widget<TextField>(find.byKey(ValueKey('pet-story-$id')))
              .controller!
              .text,
          'Ответ $id',
        );
      }
      await tester.ensureVisible(send);
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(submitted[1], submitted[0]);
      expect(find.text('Один общий текст для пары.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'shelf retries a failed write and refreshes when the pair has changed',
    (tester) async {
      final writes = <Json>[];
      PetState? updated;
      final api = await _api((request) async {
        switch (request.url.path) {
          case '/api/pet/7/album':
            return _response({
              'entries': [
                {
                  'id': 88,
                  'kind': 'souvenir',
                  'content_id': 'paper_boat',
                  'title': 'Бумажный кораблик',
                  'text': 'Сувенир с прогулки.',
                  'occurred_at': '2026-11-29T12:00:00+03:00',
                },
              ],
            });
          case '/api/pet/7/shelf/88':
            expect(request.method, 'PATCH');
            writes.add(jsonDecode(request.body) as Json);
            return writes.length == 1
                ? _response({'code': 'internal_error'}, 500)
                : _response({'code': 'pair_changed'}, 409);
          case '/api/pet':
            return _response({'status': 'unpaired'});
          default:
            throw StateError('Unexpected ${request.url.path}');
        }
      });
      await tester.pumpWidget(
        MaterialApp(
          home: PetMemoriesPage(
            service: api,
            state: PetState.fromJson(_state()),
            shelf: true,
            changed: (state) => updated = state,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final souvenir = find.text('Бумажный кораблик');
      await tester.tap(souvenir);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Поставить на полку'));
      await tester.pumpAndSettle();
      final retry = find.text('Повторить');
      expect(retry, findsOneWidget);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(writes, [
        {'pair': _pair, 'on_shelf': true},
        {'pair': _pair, 'on_shelf': true},
      ]);
      expect(updated?.stage, PetStage.unpaired);
      expect(souvenir, findsNothing);
      expect(retry, findsNothing);
    },
  );

  testWidgets(
    'an evening idea can be retried and saved for a pair without Telegram',
    (tester) async {
      const idea = PlanCard(
        title: 'Домашняя дегустация',
        duration: 45,
        cost: '0 ₽',
        preparation: 'Приготовьте три закуски.',
        steps: ['Попробуйте по очереди.'],
        backup: 'Возьмите чай.',
      );
      final evening = {
        ..._round(ready: true),
        'kind': 'quiz',
        'mode': 'build_evening',
        'title': 'Соберите вечер',
        'result': {'plan_card': idea.toJson()},
      };
      final proposals = <Json>[];
      final api = await _api((request) async {
        return switch (request.url.path) {
          '/api/pet' => _response(_state()),
          '/api/pet/7/rounds/41' => _response(evening),
          '/api/users/me' => _response({
            'user_id': 101,
            'username': 'Саша',
            'partner_id': 102,
            'pair_version': 7,
            'telegram_id': null,
          }),
          '/api/plans' => (() {
            expect(request.method, 'POST');
            proposals.add(jsonDecode(request.body) as Json);
            if (proposals.length == 1) {
              return _response({
                'error': 'partner has no linked Telegram account',
              }, 409);
            }
            return _response({'id': 17}, 201);
          })(),
          _ => throw StateError('Unexpected ${request.url.path}'),
        };
      });
      await tester.pumpWidget(
        MaterialApp(
          home: PetGamePage(
            service: api,
            state: PetState.fromJson(_state()),
            game: PetGame.quiz,
            roundId: 41,
            changed: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить во «Время вместе»'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Выбрать дату и время'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final submit = find.text('Отправить предложение');
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Эта версия сервера требует Telegram для создания плана. Повторите после обновления сервера.',
        ),
        findsOneWidget,
      );
      expect(find.text('Выбрать дату и время'), findsNothing);

      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(proposals, hasLength(2));
      final proposal = proposals.first;
      expect(proposals.last, proposal);
      expect(
        proposal.keys,
        unorderedEquals(['pair', 'card', 'draft_id', 'starts_at']),
      );
      expect(proposal['pair'], _pair);
      expect(proposal['card'], idea.toJson());
      expect(proposal['draft_id'], '0000000000000029');
      expect(
        DateTime.parse(proposal['starts_at'] as String).isAfter(DateTime.now()),
        isTrue,
      );
      expect(
        find.text(
          'Идея сохранена. Партнёр увидит предложение в разделе «Время вместе».',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
