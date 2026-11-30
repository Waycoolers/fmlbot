import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fml_mobile/api.dart';
import 'package:fml_mobile/demo_service.dart';
import 'package:fml_mobile/fml_service.dart';
import 'package:fml_mobile/models.dart';
import 'package:fml_mobile/pet_catalog.dart';
import 'package:fml_mobile/pet_demo.dart';
import 'package:fml_mobile/pet_idle.dart';
import 'package:fml_mobile/pet_models.dart';
import 'package:fml_mobile/pet_page.dart';
import 'package:fml_mobile/pet_scene.dart';
import 'package:fml_mobile/pet_visual.dart';
import 'package:fml_mobile/ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'app_test.dart' show openDemo;

void main() {
  test('demo warmth, daily rewards and purchases survive Moscow midnight', () {
    var now = DateTime.utc(2026, 11, 25, 20, 59, 59);
    final room = DemoPetRoom(now: () => now);
    const pair = PetPair(partnerId: 2, version: 0);
    expect(room.state(null).stage, PetStage.unpaired);
    expect(room.state(pair).stage, PetStage.empty);
    final created = room.create(pair, pair).pet!;
    final id = created.id;
    expect(created.balance, 1000);
    expect(room.create(pair, pair).pet!.id, id);
    expect(room.warm(pair, pair, id).pet!.egg.progress, 1);
    expect(room.warm(pair, pair, id).pet!.egg.progress, 1);

    now = DateTime.utc(2026, 11, 26, 20, 59, 59);
    final hatched = room.warm(pair, pair, id, asPartner: true).pet!;
    expect(hatched.egg.progress, 2);
    expect(hatched.hatch!.seen, isFalse);
    expect(room.seeHatch(pair, pair, id).pet!.hatch!.seen, isTrue);
    expect(
      room.warm(pair, pair, id).pet!.hatch!.species,
      hatched.hatch!.species,
    );
    expect(room.rename(pair, pair, id, ' Ириска ').pet!.hatch!.name, 'Ириска');
    final day = hatched.care!.day;
    expect(day, '2026-11-26');
    expect(hatched.care!.resetsAt, DateTime.utc(2026, 11, 26, 21));
    expect(hatched.balance, 1000);

    expect(
      room.care(pair, pair, id, PetCareAction.feed, day).pet!.balance,
      1005,
    );
    expect(
      room
          .care(pair, pair, id, PetCareAction.feed, day)
          .careResult!
          .starsAwarded,
      0,
    );
    final withBonus = room.care(
      pair,
      pair,
      id,
      PetCareAction.feed,
      day,
      asPartner: true,
    );
    expect(withBonus.careResult!.bonusStarsAwarded, 10);
    expect(withBonus.pet!.balance, 1020);
    for (final action in [PetCareAction.play, PetCareAction.stroke]) {
      room.care(pair, pair, id, action, day);
      room.care(pair, pair, id, action, day, asPartner: true);
    }
    expect(room.state(pair).pet!.balance, 1040);
    expect(room.state(pair).pet!.care!.starsEarned, 40);

    now = DateTime.utc(2026, 11, 26, 21);
    final nextDay = room.state(pair).pet!;
    expect(nextDay.care!.day, '2026-11-27');
    expect(nextDay.care!.myActions, isEmpty);
    expect(nextDay.care!.partnerActions, isEmpty);
    expect(nextDay.care!.bonusAwarded, isFalse);
    expect(nextDay.balance, 1040);
    expect(nextDay.shop.first.purchased, isFalse);
    expect(
      () => room.care(pair, pair, id, PetCareAction.feed, day),
      throwsA(isA<AppError>().having((error) => error.status, 'status', 409)),
    );
    expect(
      room
          .care(pair, pair, id, PetCareAction.feed, nextDay.care!.day)
          .pet!
          .balance,
      1045,
    );
    for (var offset = 0; offset < 2; offset++) {
      now = DateTime.utc(2026, 11, 27 + offset, 21);
      final current = room.state(pair).pet!.care!.day;
      for (final action in PetCareAction.values) {
        room.care(pair, pair, id, action, current);
        room.care(pair, pair, id, action, current, asPartner: true);
      }
    }
    expect(room.buy(pair, pair, id, PetItemKind.ball).pet!.balance, 1005);
    expect(room.buy(pair, pair, id, PetItemKind.ball).pet!.balance, 1005);

    expect(room.state(null).stage, PetStage.unpaired);
    const reconnected = PetPair(partnerId: 2, version: 1);
    expect(room.state(reconnected).stage, PetStage.empty);
    expect(() => room.create(reconnected, pair), throwsA(isA<AppError>()));
    expect(room.create(reconnected, reconnected).pet!.id, isNot(id));
  });

  testWidgets(
    'FML at 320 px can hatch, name, stroke and play dinner as partner',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openDemo(tester, size: const Size(320, 720));
      expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'FML');
      await _press(tester, find.text('Завести питомца'));
      expect(find.text('0/2'), findsOneWidget);
      await _press(tester, find.text('Согреть'));
      expect(find.text('1/2'), findsOneWidget);
      expect(find.text('Вы согрели'), findsOneWidget);
      await _press(tester, find.text('Согреть за партнёра'));
      expect(find.text('2/2'), findsOneWidget);
      expect(find.text('Партнёр согрел'), findsOneWidget);
      await _press(tester, find.text('Посмотреть вылупление'));
      expect(find.text('Посмотреть вылупление'), findsNothing);
      final quiz = find.byKey(const ValueKey('pet-daily-quiz'));
      final scene = find.byType(PetHabitat);
      expect(
        tester.getBottomLeft(quiz).dy,
        lessThan(tester.getTopLeft(scene).dy),
      );
      final idlePet = find.byType(IdlePetPortrait, skipOffstage: false);
      expect(idlePet, findsOneWidget);
      await _press(tester, find.byTooltip('Дать имя'));
      expect(idlePet, findsNothing);
      await tester.enterText(find.byType(TextFormField), 'Ириска');
      await tester.tap(find.text('Сохранить имя'));
      await tester.pumpAndSettle();
      expect(find.text('Ириска'), findsOneWidget);
      expect(idlePet, findsOneWidget);
      expect(_balance(tester), '1000 ★');

      await tester.dragFrom(const Offset(5, 160), const Offset(0, 660));
      await tester.pumpAndSettle();
      final habitat = find.byType(PetHabitat);
      expect(tester.widget<PetHabitat>(habitat).onStroke, isNotNull);
      final room = tester.getRect(habitat);
      await tester.dragFrom(
        Offset(room.left + room.width * 0.48, room.top + room.height * 0.65),
        const Offset(42, 0),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<PetHabitat>(habitat).onStroke, isNotNull);
      expect(find.text('Поглажено сегодня'), findsOneWidget);
      await _press(tester, find.text('Забота партнёра в демо'));
      expect(find.text('День заботы'), findsOneWidget);
      await tester.dragFrom(const Offset(5, 530), const Offset(0, -370));
      await tester.pumpAndSettle();
      await _press(tester, find.text('Ужин вдвоём'));
      await _press(tester, find.text('Начать за партнёра'));
      expect(find.text('Основу собрал партнёр'), findsOneWidget);
      await _press(tester, find.text('Подрумянить'));
      expect(find.text('Овсяная крошка'), findsNothing);
      await _press(tester, find.text('Грецкие орехи'));
      await _press(tester, find.text('Подать ужин'));
      expect(find.text('Тост с орехами'), findsOneWidget);
      expect(find.text('Пожелание исполнено'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  group('the current catalog in demo', () {
    late DateTime now;
    late DemoPetRoom room;
    const pair = PetPair(partnerId: 2, version: 6);
    late int id;

    setUp(() {
      now = DateTime.utc(2026, 11, 26, 18);
      final catalog =
          jsonDecode(File('assets/pet/demo_catalog.json').readAsStringSync())
              as Json;
      room = DemoPetRoom(now: () => now, catalog: catalog);
      id = room.create(pair, pair).pet!.id;
      room.warm(pair, pair, id);
      room.warm(pair, pair, id, asPartner: true);
      room.seeHatch(pair, pair, id);
    });

    PetHome home() => room.state(pair).pet!.home!;
    PetRound start(PetGame game) => room
        .startRound(
          pair,
          pair,
          id,
          home().offers.firstWhere((offer) => offer.game == game),
        )
        .round!;
    List<PetAnswer> options(PetRound round, {bool skipFirst = false}) => [
      for (final (i, card) in round.cards.indexed)
        if (skipFirst && i == 0)
          PetAnswer(card.id, skipped: true)
        else
          PetAnswer(
            card.id,
            optionId: card.options.first.id,
            guessId: round.mode == PetQuizMode.guessChoice
                ? card.options.first.id
                : null,
          ),
    ];

    void finishQuiz({bool care = true}) {
      if (care) {
        final day = home().day;
        room.stroke(pair, pair, id, day);
        room.stroke(pair, pair, id, day, partner: true);
      }
      final quiz = start(PetGame.quiz);
      final waiting = room
          .playRound(pair, pair, id, quiz, options(quiz))
          .round!;
      room.playRound(pair, pair, id, waiting, null, partner: true);
    }

    test('reading the room unlocks the walk at exactly five full days', () {
      final hatchedAt = now;
      for (var offset = 0; offset < 4; offset++) {
        now = hatchedAt.add(Duration(days: offset));
        finishQuiz(care: offset < 3);
      }

      final milestone = hatchedAt.add(const Duration(days: 5));
      now = milestone.subtract(const Duration(microseconds: 1));
      final before = home();
      expect(before.age, PetAge.baby);
      expect(before.growthEvent, isNull);
      expect(
        before.offers.singleWhere((o) => o.game == PetGame.walk).available,
        isFalse,
      );

      now = milestone;
      final after = home();
      expect(after.age, PetAge.grown);
      expect(after.growthEvent?.occurredAt, milestone);
      expect(
        after.offers.singleWhere((o) => o.game == PetGame.walk).available,
        isTrue,
      );
      expect(home().age, PetAge.grown);
      final recorded = room
          .album(pair, id, null)
          .entries
          .singleWhere(
            (entry) => entry.kind == 'growth' && entry.contentId == 'grown',
          );
      expect(recorded.occurredAt, milestone);
    });

    test(
      'a demo story continues after midnight and becomes ready on its own',
      () {
        now = now.add(const Duration(days: 1));
        final first = start(PetGame.story);
        final drafted = options(first);
        drafted[0] = PetAnswer(
          first.cards.first.id,
          text: 'Трамвай из мармелада',
        );
        final waiting = room.playRound(pair, pair, id, first, drafted);
        expect(waiting.starsAwarded, 10);
        expect(waiting.round!.canPlay, isFalse);
        expect(
          waiting.round!.moves.single.answers.first.text,
          drafted.first.text,
        );
        final day = home().day;
        now = now.add(const Duration(days: 1));
        expect(home().day, isNot(day));
        expect(home().rounds.single.id, first.id);
        final accepted = room.playRound(
          pair,
          pair,
          id,
          room.round(pair, id, first.id),
          null,
          partner: true,
        );
        expect(accepted.starsAwarded, 30);
        expect(accepted.round!.status, PetRoundStatus.generating);
        expect(accepted.round!.moves.last.answers, isEmpty);
        now = now.add(const Duration(seconds: 1));
        expect(
          room.round(pair, id, first.id).status,
          PetRoundStatus.generating,
        );
        now = now.add(const Duration(seconds: 1));
        final ready = room.round(pair, id, first.id);
        expect(ready.status, PetRoundStatus.ready);
        expect(ready.canRetryGeneration, isFalse);
        expect(ready.result!.story!.text, contains('Трамвай из мармелада'));
        final storyText = ready.result!.story!.text;
        expect(
          RegExp(r'\S+').allMatches(storyText).length,
          inInclusiveRange(220, 300),
        );
        expect(storyText.split('\n\n'), hasLength(5));
        expect(
          room
              .album(pair, id, null)
              .entries
              .where((entry) => entry.roundId == first.id)
              .single
              .text,
          ready.result!.story!.text,
        );
        expect(room.state(pair).pet!.balance, 1040);
      },
    );

    test('daily quiz has three modes and exposes only shared answers', () {
      final wave = start(PetGame.quiz);
      final waiting = room
          .playRound(pair, pair, id, wave, options(wave, skipFirst: true))
          .round!;
      final revealed = room
          .playRound(pair, pair, id, waiting, null, partner: true)
          .round!;
      expect(revealed.result!.quiz!.compared, 4);
      expect(
        revealed.result!.quiz!.cards.map((card) => card.id),
        isNot(contains(wave.cards.first.id)),
      );
      expect(revealed.moves.every((move) => move.answers.isEmpty), isTrue);
      expect(
        home().decks.any((deck) => deck.adultOnly && !deck.available),
        isTrue,
      );
      now = now.add(const Duration(days: 1));
      final guessing = start(PetGame.quiz);
      expect(guessing.mode, PetQuizMode.guessChoice);
      final myTurn = room
          .playRound(pair, pair, id, guessing, null, partner: true)
          .round!;
      expect(myTurn.canPlay, isTrue);
      expect(myTurn.moves.single.answers, isEmpty);
      final score = room
          .playRound(pair, pair, id, myTurn, options(myTurn))
          .round!
          .result!
          .quiz!;
      expect(score.mineCorrect, 5);
      now = now.add(const Duration(days: 1));
      final evening = start(PetGame.quiz);
      expect(evening.mode, PetQuizMode.buildEvening);
      final eveningWaiting = room
          .playRound(pair, pair, id, evening, options(evening))
          .round!;
      final idea = room
          .playRound(pair, pair, id, eveningWaiting, null, partner: true)
          .round!
          .result!
          .planCard;
      expect(idea?.title, isNotEmpty);
    });

    test('walk and six lighthouse turns restore their endings and shelf', () {
      for (var day = 0; day < 4; day++) {
        finishQuiz();
        now = now.add(const Duration(days: 1));
      }
      now = now.add(const Duration(days: 1, seconds: 1));
      expect(home().age, PetAge.grown);
      final walk = start(PetGame.walk);
      final awaiting = room
          .playRound(pair, pair, id, walk, options(walk))
          .round!;
      expect(awaiting.moves.first.answers.single.optionId, 'pond');
      final finish = room
          .playRound(pair, pair, id, awaiting, null, partner: true)
          .round!;
      expect(finish.result!.outcome!.souvenirId, 'glowing_shell');
      expect(home().map, 'fragment');
      final shell = room
          .album(pair, id, null)
          .entries
          .singleWhere((entry) => entry.contentId == 'glowing_shell');
      final pinned = room.shelf(pair, pair, id, shell.id, true);
      expect(pinned.pet!.home!.shelf.single.onShelf, isTrue);
      for (var day = 0; day < 7; day++) {
        finishQuiz(care: day < 5);
        now = now.add(const Duration(days: 1));
      }
      expect(home().age, PetAge.adult);
      expect(home().map, 'route');
      var lighthouse = start(PetGame.lighthouse);
      for (var turn = 1; turn <= 6; turn++) {
        final view = room.round(pair, id, lighthouse.id);
        expect(view.turn, turn);
        lighthouse = room
            .playRound(
              pair,
              pair,
              id,
              view,
              turn.isOdd ? options(view) : null,
              partner: turn.isEven,
            )
            .round!;
      }
      final ready = room.round(pair, id, lighthouse.id);
      expect(ready.chapterId, 'window_light');
      expect(ready.moves.length, 6);
      expect(ready.result!.outcome!.souvenirId, 'glass_light');
      expect(
        room
            .album(pair, id, null)
            .entries
            .any(
              (entry) => entry.roundId == lighthouse.id && !entry.isSouvenir,
            ),
        isTrue,
      );
    });
  });

  test('published v3 journey choices retain their catalog labels', () {
    final catalog =
        jsonDecode(File('assets/pet/demo_catalog.json').readAsStringSync())
            as Json;
    final round = PetRound.fromJson({
      'id': 1,
      'kind': 'lighthouse',
      'content_id': 'lighthouse',
      'content_version': 3,
      'status': 'open',
      'title': 'История у маяка',
      'moves': [
        {
          'turn': 1,
          'answers': [const PetAnswer('road', optionId: 'water').toJson()],
        },
        {
          'turn': 2,
          'answers': [const PetAnswer('road_sign', optionId: 'flags').toJson()],
        },
      ],
    });
    final move = round.moves.last;
    expect(
      petJourneyOption(catalog, round, move, move.answers.single),
      'Пойти к флажкам',
    );
  });

  testWidgets('pet idle motion respects the system motion setting', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 280,
              child: PetScene(species: PetSpecies.fox),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(IdlePetPortrait), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets(
    'a stroke stays with the fox and nearby drags stay with the list',
    (tester) async {
      final scroll = ScrollController();
      var reactions = 0;
      var sent = 0;
      var refreshes = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RefreshIndicator(
              onRefresh: () async {
                refreshes++;
              },
              child: ListView(
                controller: scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  PetHabitat(
                    age: PetAge.baby,
                    items: const {},
                    shelf: const [],
                    animate: false,
                    onStrokeMovement: () => reactions++,
                    onStroke: () => sent++,
                  ),
                  const SizedBox(height: 1000),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final actor = tester.getRect(
        find.byKey(const ValueKey('pet-stroke-target')),
      );
      final inside = Offset(actor.center.dx, actor.top + actor.height * 0.66);
      final outside = Offset(actor.center.dx, actor.top + actor.height * 0.27);

      for (final delta in [
        const Offset(0, -180),
        const Offset(0, 180),
        const Offset(-180, 0),
        const Offset(180, 0),
      ]) {
        final gesture = await tester.startGesture(inside);
        await gesture.moveBy(delta / 3);
        await tester.pump();
        expect(reactions, sent + 1);
        await gesture.moveBy(delta * 2 / 3);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(reactions, sent);
        expect(scroll.offset, 0);
      }
      expect(sent, 4);
      await tester.dragFrom(outside, const Offset(0, -180));
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      expect(sent, 4);
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.dragFrom(outside, const Offset(0, 270));
      await tester.pumpAndSettle();
      expect(refreshes, 1);
      expect(sent, 4);
      await tester.pumpWidget(const SizedBox.shrink());
      scroll.dispose();
    },
  );

  testWidgets(
    'a pending daily quiz and its unread result survive the day change',
    (tester) async {
      final demo = DemoService();
      final empty = (await tester.runAsync(demo.petState))!;
      final pair = empty.pair!;
      final egg = await demo.createPet(pair);
      final id = egg.pet!.id;
      final warm = await demo.warmPet(pair, id);
      await demo.demoPartnerPetMove(warm);
      final home = await demo.seePetHatch(pair, id);
      final offer = home.pet!.home!.offers.singleWhere(
        (item) => item.game == PetGame.quiz,
      );
      final started = await demo.startPetRound(pair, id, offer);
      final round = started.round!;
      final waiting = await demo.playPetRound(pair, id, round, [
        for (final card in round.cards)
          PetAnswer(card.id, optionId: card.options.first.id),
      ]);
      await demo.demoNextPetDay(waiting);

      await tester.pumpWidget(MaterialApp(home: PetPage(service: demo)));
      await tester.pumpAndSettle();
      final quiz = find.byKey(const ValueKey('pet-daily-quiz'));
      Finder status(String label) =>
          find.descendant(of: quiz, matching: find.text(label));
      expect(status('Ждём партнёра'), findsOneWidget);
      await tester.tap(quiz);
      await tester.pumpAndSettle();
      expect(find.text('Ждём партнёра'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await demo.demoPetRound(waiting, waiting.round!);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(status('Результат готов'), findsOneWidget);
      await tester.tap(quiz);
      await tester.pumpAndSettle();
      expect(find.text('5 совпадений из 5'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(status('Начать квиз'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('the second authenticated room shows a shared purchase on poll', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    var purchased = false;
    var purchaseRequests = 0;

    FmlApi client(String viewer, int partner) => FmlApi(
      Backend('https://$viewer.example.test', 'https://$viewer.example.test'),
      onSessionExpired: () => fail('Unexpected expiry'),
      client: MockClient((request) async {
        if (request.url.path == '/auth/token') {
          return http.Response(
            '{"access_token":"access-$viewer","refresh_token":"refresh-$viewer"}',
            200,
          );
        }
        final pair = {'partner_id': partner, 'version': 19};
        expect(request.headers['Authorization'], 'Bearer access-$viewer');
        if (request.url.path == '/pet/7/purchases') {
          expect(request.method, 'POST');
          expect(viewer, 'buyer');
          expect(jsonDecode(request.body), {'pair': pair, 'item_id': 'ball'});
          purchaseRequests++;
          purchased = true;
        } else {
          expect(request.method, 'GET');
          expect(request.url.path, '/pet');
        }
        return http.Response(
          jsonEncode({
            'status': 'hatched',
            'pair': pair,
            'pet': {
              'id': 7,
              'egg': {
                'progress': 2,
                'required': 2,
                'warmed_by_me': true,
                'warmed_by_partner': true,
              },
              'hatch': {'species': 'winged_dragon', 'seen': true},
              'balance': purchased ? 0 : 20,
              'care': {
                'day': '2026-11-27',
                'resets_at': '2026-11-28T00:00:00+03:00',
                'my_actions': ['feed'],
                'partner_actions': ['feed'],
                'action_reward': 5,
                'bonus_reward': 10,
                'bonus_awarded': true,
                'stars_earned': 20,
                'daily_max': 40,
              },
              'shop': [
                {
                  'id': 'ball',
                  'price': 20,
                  'purchased': purchased,
                  'can_buy': !purchased,
                },
                {'id': 'bed', 'price': 40, 'purchased': true, 'can_buy': false},
                {
                  'id': 'star_lamp',
                  'price': 75,
                  'purchased': true,
                  'can_buy': false,
                },
              ],
            },
          }),
          200,
        );
      }),
    );

    final buyer = client('buyer', 102);
    final partner = client('partner', 101);
    addTearDown(buyer.close);
    addTearDown(partner.close);
    await buyer.authenticate('Первый', 'ValidTest1', register: false);
    await partner.authenticate('Второй', 'ValidTest2', register: false);
    const buyerRoomKey = ValueKey('buyer-room');
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: [
            Expanded(
              child: PetPage(key: buyerRoomKey, service: buyer),
            ),
            Expanded(child: PetPage(service: partner)),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pet-room-bed')), findsNWidgets(2));
    expect(find.byKey(const ValueKey('pet-room-star_lamp')), findsNWidgets(2));
    await _press(
      tester,
      find.descendant(
        of: find.byKey(buyerRoomKey),
        matching: find.text('Магазин'),
      ),
    );
    final ballListing = find.descendant(
      of: find.byKey(buyerRoomKey),
      matching: find.byKey(const ValueKey('pet-shop-ball')),
    );
    await _press(tester, ballListing);
    expect(find.text(PetItemKind.ball.description), findsOneWidget);
    expect(purchaseRequests, 0);
    await tester.tap(find.text('Купить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Подтвердить покупку'));
    await tester.pumpAndSettle();
    final roomBall = find.byKey(const ValueKey('pet-room-ball'));
    expect(purchaseRequests, 1);
    await _press(tester, ballListing);
    expect(find.text(PetItemKind.ball.description), findsOneWidget);
    expect(find.text('Куплено'), findsOneWidget);
    expect(find.text('Купить'), findsNothing);
    await tester.tap(find.text('Закрыть'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.descendant(
        of: find.byKey(buyerRoomKey),
        matching: find.byType(ListView),
      ),
      const Offset(0, 900),
    );
    await tester.pumpAndSettle();
    expect(roomBall, findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(roomBall, findsNWidgets(2));
    await _press(
      tester,
      find.descendant(
        of: find.byKey(buyerRoomKey),
        matching: find.byKey(const ValueKey('pet-action-ball')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1760));
    await tester.pumpAndSettle();
    expect(find.text('Лисёнок принёс мячик'), findsOneWidget);
    expect(purchaseRequests, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('retry, visible polling and app resume reload server state', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    var failed = true;
    var paired = false;
    var reads = 0;
    final api = FmlApi(
      Backend('https://example.test/api', 'https://example.test/login'),
      onSessionExpired: () => fail('Unexpected expiry'),
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/token')) {
          return http.Response(
            '{"access_token":"access","refresh_token":"refresh"}',
            200,
          );
        }
        expect(request.url.path, '/api/pet');
        expect(request.headers['Authorization'], 'Bearer access');
        reads++;
        if (failed) throw http.ClientException('Offline');
        return http.Response(
          paired
              ? '{"status":"empty","pair":{"partner_id":2,"version":0}}'
              : '{"status":"unpaired"}',
          200,
        );
      }),
    );
    addTearDown(api.close);
    await api.authenticate('Тест', 'ValidTest1', register: false);
    await tester.pumpWidget(MaterialApp(home: PetPage(service: api)));
    await tester.pumpAndSettle();
    expect(find.text('Не удалось обновить комнату'), findsOneWidget);
    failed = false;
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('Подключить партнёра'), findsOneWidget);

    paired = true;
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Завести питомца'), findsOneWidget);
    final beforePause = reads;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 6));
    expect(reads, beforePause);
    paired = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(reads, beforePause + 1);
    expect(find.text('Подключить партнёра'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'care sends the expected pair and day and decodes a stale-day error',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final api = FmlApi(
        Backend('https://example.test/api', 'https://example.test/login'),
        onSessionExpired: () => fail('Unexpected expiry'),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/auth/token')) {
            return http.Response(
              '{"access_token":"access","refresh_token":"refresh"}',
              200,
            );
          }
          expect(request.url.path, '/api/pet/10/care');
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {
            'pair': {'partner_id': 2, 'version': 0},
            'action': 'feed',
            'day': '2026-11-26',
          });
          return http.Response('{"code":"care_day_changed"}', 409);
        }),
      );
      addTearDown(api.close);
      await api.authenticate('Тест', 'ValidTest1', register: false);
      await expectLater(
        api.careForPet(
          const PetPair(partnerId: 2, version: 0),
          10,
          PetCareAction.feed,
          '2026-11-26',
        ),
        throwsA(
          isA<AppError>().having(
            (error) => error.message,
            'message',
            contains('В Москве уже новый день'),
          ),
        ),
      );
    },
  );
}

Future<void> _press(WidgetTester tester, Finder control) async {
  await tester.scrollUntilVisible(
    control,
    95,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(control);
  await tester.pumpAndSettle();
}

String _balance(WidgetTester tester) =>
    tester.widget<StatusLabel>(find.byKey(const ValueKey('pet-balance'))).label;
