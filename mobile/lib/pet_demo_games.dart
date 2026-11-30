import 'dart:convert';

import 'fml_service.dart';
import 'models.dart';
import 'pet_models.dart';

const _moscow = Duration(hours: 3);
DateTime _mskDay(DateTime time) {
  final shifted = time.toUtc().add(_moscow);
  return DateTime.utc(shifted.year, shifted.month, shifted.day);
}

final class DemoPetGames {
  DemoPetGames(this.catalog, this.now) : hatchedAt = now() {
    _record('hatch', 'hatch', 'Лисёнок вылупился', 'Вы согрели яйцо вдвоём.');
  }

  final Json catalog;
  final DateTime Function() now;
  final DateTime hatchedAt;
  final _strokes = <String, Map<bool, DateTime>>{};
  final _activities = <({String kind, DateTime at})>[];
  final _rounds = <_DemoRound>[];
  final _album = <Json>[];
  final _dinners = <String, List<({bool partner, Json answer})>>{};
  final _seenQuizCards = <String>{};
  DateTime? _grownAt;
  DateTime? _adultAt;
  bool resting = false;
  int _nextId = 1;

  DateTime get _date => _mskDay(now());
  DateTime get _reset => _date.add(const Duration(days: 1) - _moscow);
  DateTime get _growNotBefore => hatchedAt.add(const Duration(days: 5));
  String get day => _date.toIso8601String().substring(0, 10);
  int get elapsedDays => _date.difference(_mskDay(hatchedAt)).inDays;
  bool get walkDone => _activities.any((activity) => activity.kind == 'walk');
  bool get dinnerToday => elapsedDays.isEven;
  int get version => catalog['version'] as int;
  PetAge get age => _ageAt(now());

  PetAge _ageAt(DateTime at) => switch ((_grownAt, _adultAt)) {
    (_, final DateTime adult) when !adult.isAfter(at) => PetAge.adult,
    (final DateTime grown, _) when !grown.isAfter(at) => PetAge.grown,
    _ => PetAge.baby,
  };

  void _record(
    String kind,
    String contentId,
    String title,
    String text, {
    int? roundId,
    DateTime? occurredAt,
  }) {
    _album.insert(0, {
      'id': _nextId++,
      'kind': kind,
      'content_id': contentId,
      'title': title,
      'text': text,
      'occurred_at': (occurredAt ?? now()).toUtc().toIso8601String(),
      'round_id': ?roundId,
      'on_shelf': false,
    });
  }

  void _recordGrowth(PetAge value, DateTime at) {
    _record(
      'growth',
      value.name,
      value == PetAge.adult ? 'Лисёнок стал взрослым' : 'Лисёнок подрос',
      value.title,
      occurredAt: at,
    );
  }

  void _grow() {
    if (_adultAt != null) return;
    final sharedCare = [
      for (final strokes in _strokes.values)
        if (strokes.length == 2)
          strokes.values.reduce((a, b) => a.isAfter(b) ? a : b),
    ]..sort();
    if (_grownAt == null && _activities.length >= 4 && sharedCare.length >= 3) {
      final milestone = [
        _growNotBefore,
        _activities[3].at,
        sharedCare[2],
      ].reduce((a, b) => a.isAfter(b) ? a : b);
      if (!milestone.isAfter(now())) {
        _grownAt = milestone;
        _recordGrowth(PetAge.grown, milestone);
      }
    }
    if (_grownAt case final DateTime grown) {
      final afterGrowth = _activities.where((event) => event.at.isAfter(grown));
      if (afterGrowth.length >= 8 &&
          afterGrowth.any((event) => event.kind == 'walk') &&
          sharedCare.where((at) => at.isAfter(grown)).length >= 5) {
        _adultAt = now();
        _recordGrowth(PetAge.adult, _adultAt!);
      }
    }
  }

  void stroke(String expectedDay, {bool partner = false}) {
    _checkDay(expectedDay);
    resting = false;
    (_strokes[day] ??= {}).putIfAbsent(partner, now);
    _grow();
  }

  void _checkDay(String expectedDay) {
    if (expectedDay != day) {
      throw const AppError(
        'В Москве начался новый день.',
        status: 409,
        code: 'mission_day_changed',
      );
    }
  }

  Json get _dinner {
    final dinners = catalog['demo_dinners'] as List;
    return dinners[(elapsedDays ~/ 2) % dinners.length] as Json;
  }

  List<Json> _dinnerCards(String group) =>
      (_dinner[group] as List).cast<Json>();

  Json _dinnerCard(String group, Object? id) =>
      _dinnerCards(group).firstWhere((card) => card['id'] == id);

  Json? _plate(Json answer) {
    final ingredients = (answer['base_ingredient_ids'] as List? ?? const [])
        .toSet();
    if (ingredients.length != 2) return null;
    return _dinnerCards('plates')
        .where(
          (plate) =>
              plate['base_id'] == answer['base_id'] &&
              ingredients.containsAll(plate['ingredient_ids'] as List),
        )
        .firstOrNull;
  }

  List<Json> _finishes(Json plate) => _dinnerCards('finishes')
      .where((finish) => (plate['finish_ids'] as List).contains(finish['id']))
      .toList();

  Json? mission() {
    if (!dinnerToday) return null;
    final moves = _dinners[day] ?? [];
    final first = moves.firstOrNull?.answer;
    final plate = first == null ? null : _plate(first);
    final finishes = plate == null ? <Json>[] : _finishes(plate);
    final second = moves.length == 2 ? moves[1].answer : null;
    final result = second == null
        ? null
        : finishes.firstWhere(
            (finish) =>
                finish['method_id'] == second['method_id'] &&
                finish['addition_id'] == second['addition_id'],
          );
    final wish = _dinner['wish'] as Json?;
    final wishMet = wish == null || result == null
        ? null
        : (result['traits'] as List? ?? const []).contains(wish['id']);
    return {
      'type': 'dinner',
      'variant_id': _dinner['id'],
      'day': day,
      'resets_at': _reset.toIso8601String(),
      'current_turn': moves.length < 2 ? moves.length + 1 : null,
      'can_play': moves.isEmpty || (moves.length == 1 && moves.first.partner),
      'turns': [
        for (final (i, move) in moves.indexed)
          {'turn': i + 1, 'by_me': !move.partner, 'answer': move.answer},
      ],
      'completed': moves.length == 2,
      'stars_earned': [0, 10, 40][moves.length],
      'dinner': {
        'compose': {
          'wish': ?wish,
          if (plate == null) ...{
            'bases': _dinner['bases'],
            'ingredients': _dinner['ingredients'],
            'plate_options': _dinner['plates'],
          } else ...{
            'plate': {
              'base': _dinnerCard('bases', plate['base_id']),
              'ingredients': [
                for (final id in plate['ingredient_ids'] as List)
                  _dinnerCard('ingredients', id),
              ],
            },
            'methods': _dinnerCards('methods')
                .where(
                  (card) => finishes.any(
                    (finish) => finish['method_id'] == card['id'],
                  ),
                )
                .toList(),
            'additions': _dinnerCards('additions')
                .where(
                  (card) => finishes.any(
                    (finish) => finish['addition_id'] == card['id'],
                  ),
                )
                .toList(),
            'finish_options': finishes,
          },
          if (result != null)
            'result': {
              ...result,
              'reaction': wishMet == true
                  ? result['wish_reaction']
                  : result['reaction'],
              'wish_met': ?wishMet,
            },
        },
      },
    };
  }

  int dinner(PetMission expected, Json? answer, {bool partner = false}) {
    _checkDay(expected.day);
    if (!dinnerToday || expected.variantId != _dinner['id']) {
      throw const AppError(
        'Предложение обновилось.',
        status: 409,
        code: 'pet_offer_changed',
      );
    }
    final moves = _dinners[day] ??= [];
    final turn = moves.length + 1;
    final submitted = expected.turn;
    if (submitted != null && submitted > 0 && submitted < turn) {
      final saved = moves[submitted - 1];
      if (saved.partner == partner &&
          (answer == null ||
              (submitted == 1
                  ? _plate(answer) != null &&
                        _plate(answer) == _plate(saved.answer)
                  : answer['method_id'] == saved.answer['method_id'] &&
                        answer['addition_id'] ==
                            saved.answer['addition_id']))) {
        return 0;
      }
    }
    if (turn > 2 ||
        expected.turn != turn ||
        (turn == 2 && moves.first.partner == partner)) {
      throw const AppError(
        'Ход уже изменился.',
        status: 409,
        code: 'mission_turn_unavailable',
      );
    }
    final firstPlate = _dinnerCards('plates').first;
    final possible = turn == 2
        ? _finishes(_plate(moves.first.answer)!)
        : <Json>[];
    final resolved =
        answer ??
        (turn == 1
            ? {
                'base_id': firstPlate['base_id'],
                'base_ingredient_ids': firstPlate['ingredient_ids'],
              }
            : {
                'method_id': possible.first['method_id'],
                'addition_id': possible.first['addition_id'],
              });
    final correct = turn == 1
        ? _plate(resolved) != null
        : possible.any(
            (finish) =>
                finish['method_id'] == resolved['method_id'] &&
                finish['addition_id'] == resolved['addition_id'],
          );
    if (!correct) {
      throw const AppError(
        'Это сочетание недоступно для вашей тарелки.',
        status: 422,
        code: 'mission_wrong_answer',
      );
    }
    moves.add((partner: partner, answer: resolved));
    if (turn == 2) {
      _activities.add((kind: 'dinner', at: now()));
      _grow();
    }
    return turn == 1 ? 10 : 30;
  }

  Json home() {
    _grow();
    for (final round in _rounds) {
      _updateStory(round);
    }
    final strokes = _strokes[day] ?? {};
    final decks = (catalog['decks'] as List).cast<Json>();
    final growth = _album
        .where((entry) => entry['kind'] == 'growth')
        .firstOrNull;
    final lastStory = _album
        .where((entry) => entry['kind'] == 'story')
        .firstOrNull;
    final latestCompleted = {
      for (final round in _rounds)
        if (round.complete) round.game: round.id,
    };
    return {
      'day': day,
      'resets_at': _reset.toIso8601String(),
      'care': {
        'stroked_by_me': strokes.containsKey(false),
        'stroked_by_partner': strokes.containsKey(true),
        'completed': strokes.length == 2,
      },
      'age': age.name,
      'resting': resting,
      if (growth != null)
        'growth_event': {'age': age.name, 'occurred_at': growth['occurred_at']},
      if (lastStory != null)
        'last_story': {
          'round_id': lastStory['round_id'],
          'title': lastStory['title'],
        },
      'offers': [
        for (final game in [
          dinnerToday ? PetGame.dinner : PetGame.story,
          PetGame.quiz,
          PetGame.walk,
          PetGame.lighthouse,
        ])
          _offer(game),
      ],
      'rounds': [
        for (final round in _rounds.reversed)
          if (round.status != PetRoundStatus.ready ||
              round.day == day ||
              round.id == latestCompleted[round.game])
            round.summary(),
      ],
      'decks': [
        for (final deck in decks)
          {
            ...deck,
            'available':
                age.index >=
                PetAge.values.byName(deck['min_age'] as String).index,
          },
      ],
      'map': walkDone
          ? (age == PetAge.adult ? 'route' : 'fragment')
          : 'missing',
      'shelf': [
        for (final entry in _album.reversed)
          if (entry['on_shelf'] == true) entry,
      ],
    };
  }

  ({Json data, PetQuizMode? mode}) _content(PetGame game) {
    switch (game) {
      case PetGame.dinner:
        return (data: {'id': _dinner['id'], 'title': game.title}, mode: null);
      case PetGame.story:
        final stories = catalog['stories'] as List;
        return (
          data: stories[(elapsedDays ~/ 2) % stories.length] as Json,
          mode: null,
        );
      case PetGame.quiz:
        final mode =
            PetQuizMode.values[elapsedDays % PetQuizMode.values.length];
        final startAge = _ageAt(_date.subtract(_moscow));
        final decks = (catalog['decks'] as List)
            .cast<Json>()
            .where(
              (entry) =>
                  PetAge.values.byName(entry['min_age'] as String).index <=
                  startAge.index,
            )
            .toList();
        final deck = decks[(elapsedDays ~/ 3) % decks.length];
        return (
          data: mode == PetQuizMode.buildEvening
              ? catalog['evening'] as Json
              : deck,
          mode: mode,
        );
      default:
        return (data: catalog[game.name] as Json, mode: null);
    }
  }

  Json _offer(PetGame game) {
    final content = _content(game);
    final offerDay = game.isJourney ? null : day;
    final saved = _rounds
        .where((round) => round.game == game && round.day == offerDay)
        .firstOrNull;
    final locked =
        game == PetGame.walk && age == PetAge.baby ||
        game == PetGame.lighthouse && age != PetAge.adult;
    final quizOpen =
        game == PetGame.quiz &&
        _rounds.any((round) => round.game == game && !round.complete);
    final dinnerDone =
        game == PetGame.dinner && mission()?['completed'] == true;
    final data = saved?.data ?? content.data;
    return {
      'kind': game.name,
      'content_id': data['id'],
      'title': data['title'],
      'content_version': version,
      'day': ?offerDay,
      if ((saved?.mode ?? content.mode) case final PetQuizMode mode)
        'mode': mode.code,
      if (saved != null) 'round_id': saved.id,
      'available': saved == null && !locked && !quizOpen && !dinnerDone,
      if (locked)
        'reason': 'age_locked'
      else if (quizOpen && saved == null)
        'reason': 'quiz_open',
    };
  }

  PetRound start(PetOffer request) {
    final current = PetOffer.fromJson(_offer(request.game));
    if (request.game.isMission ||
        (request.game == PetGame.story && dinnerToday) ||
        !current.available && current.roundId == null ||
        current.day != request.day ||
        current.contentId != request.contentId ||
        current.contentVersion != request.contentVersion) {
      throw const AppError(
        'Предложение обновилось.',
        status: 409,
        code: 'pet_offer_changed',
      );
    }
    if (current.roundId case final int id) return view(id);
    final content = _content(request.game);
    final data = content.data;
    if (request.game == PetGame.quiz &&
        content.mode != PetQuizMode.buildEvening) {
      final cards = (data['cards'] as List).cast<Json>();
      final first = [
        ...cards.where((card) => !_seenQuizCards.contains(card['id'])),
        ...cards.where((card) => _seenQuizCards.contains(card['id'])),
      ].take(5).toList();
      _seenQuizCards.addAll(first.map((card) => card['id'] as String));
      return _startRound(current, {...data, 'cards': first});
    }
    return _startRound(current, data);
  }

  PetRound _startRound(PetOffer offer, Json data) {
    final round = _DemoRound(
      _nextId++,
      offer.game,
      offer.mode,
      data,
      offer.day,
      version,
    );
    _rounds.add(round);
    return view(round.id);
  }

  _DemoRound _find(int id) =>
      _rounds.where((round) => round.id == id).firstOrNull ??
      (throw const AppError(
        'Раунд больше недоступен.',
        status: 409,
        code: 'pet_round_changed',
      ));

  PetRound view(int id) {
    final round = _find(id);
    _updateStory(round);
    return PetRound.fromJson(round.view());
  }

  int play(
    PetRound expected,
    List<PetAnswer>? answers, {
    bool partner = false,
  }) {
    final round = _find(expected.id);
    final turn = round.turn;
    final submitted = expected.turn;
    if (submitted != null && submitted > 0 && submitted < turn) {
      final saved = round.moves[submitted - 1];
      String encode(List<PetAnswer> items) => jsonEncode(
        (items.toList()..sort((a, b) => a.cardId.compareTo(b.cardId)))
            .map((answer) => answer.toJson())
            .toList(),
      );
      if (saved.partner == partner &&
          (answers == null || encode(answers) == encode(saved.answers))) {
        return 0;
      }
    }
    if (round.complete ||
        expected.turn != turn ||
        (turn.isEven && round.moves.last.partner == partner)) {
      throw const AppError(
        'Очередь хода изменилась.',
        status: 409,
        code: 'mission_turn_unavailable',
      );
    }
    final cards = round.cardsFor(turn);
    final chosen =
        answers ??
        [
          for (final card in cards)
            PetAnswer(
              card.id,
              optionId: card.options.first.id,
              guessId: round.mode == PetQuizMode.guessChoice
                  ? card.options.first.id
                  : null,
            ),
        ];
    round.moves.add((partner: partner, answers: chosen));
    if (!round.complete) return round.game == PetGame.story ? 10 : 0;
    if (round.game != PetGame.lighthouse) {
      _activities.add((kind: round.mode?.code ?? round.game.name, at: now()));
      _grow();
    }
    switch (round.game) {
      case PetGame.story:
        round.status = PetRoundStatus.generating;
        round.generationAt = now().add(const Duration(seconds: 2));
        return 30;
      case PetGame.quiz:
        round.result = round.quizResult();
        final quiz = round.result?['quiz'] as Json?;
        if (round.mode == PetQuizMode.sameWave &&
            round.data['min_age'] == 'baby' &&
            (quiz?['matches'] as int? ?? 0) >= 4) {
          _record(
            'souvenir',
            'star_garland',
            'Гирлянда из двух звёзд',
            'Вы совпали не менее чем в четырёх ответах лёгкого квиза.',
            roundId: round.id,
          );
        }
      case PetGame.walk || PetGame.lighthouse:
        final selections = round.choices;
        final first = selections[round.game == PetGame.walk ? 0 : 2];
        final outcome =
            (round.data['endings'] as Json)['$first|${selections.last}']
                as Json;
        round.result = {'outcome': outcome};
        _record(
          round.game.name,
          round.data['id'] as String,
          outcome['title'] as String,
          outcome['text'] as String,
          roundId: round.id,
        );
        _record(
          'souvenir',
          outcome['souvenir_id'] as String,
          outcome['souvenir_title'] as String,
          outcome['text'] as String,
          roundId: round.id,
        );
        if (round.data['extra'] case final Json extra) {
          _record(
            'souvenir',
            extra['id'] as String,
            extra['title'] as String,
            extra['text'] as String,
            roundId: round.id,
          );
        }
      default:
        break;
    }
    return 0;
  }

  void _updateStory(_DemoRound round) {
    final readyAt = round.generationAt;
    if (readyAt == null ||
        round.status != PetRoundStatus.generating ||
        now().isBefore(readyAt)) {
      return;
    }
    final hints = [
      for (final (i, move) in round.moves.indexed)
        for (final answer in move.answers)
          answer.text ??
              round
                  .cardsFor(i + 1)
                  .where((card) => card.id == answer.cardId)
                  .first
                  .labelFor(answer.optionId) ??
              '',
    ];
    final title = round.data['title'] as String;
    final text =
        '''
Вечером, когда на окнах зажглись последние огни, лисёнок нашёл под дверью конверт. На нём стояла короткая подпись «${hints[0]}». В конверте лежал листок с записью «${hints[1]}» и нарисованными следами. Следы вели вдоль забора. Лисёнок взял фонарь и решил проверить, дойдут ли они до самой реки.

У реки не было моста. Паромщик давно ушёл домой, и от его лодки на берегу осталась только мокрая верёвка. К ней была привязана бирка «${hints[2]}». Лисёнок потянул за верёвку. Из камышей выплыла деревянная доска, достаточно широкая, чтобы на ней поместились двое. Кто-то уже стоял на другом берегу и размахивал рукавом.

На доске оказалась вторая записка. «${hints[3]}», прочёл лисёнок. Он поднял фонарь повыше, и незнакомец на берегу поднял свой. Так они договорились, куда плыть. Когда доска коснулась песка, незнакомец показал лисёнку смятый листок. Там было написано «${hints[4]}». Он ждал помощи с самого утра и боялся, что в темноте его никто не заметит.

Они сели на берегу и при свете двух фонарей придумали, что делать дальше. На обороте последнего листка лисёнок оставил запись «${hints[5]}». Теперь её легко было найти тому, кто придёт сюда утром. Незнакомец засмеялся, потому что весь день не знал, с чего начать, а теперь у него были и план, и попутчик.

На обратном пути лисёнок привязал доску к верёвке и оставил фонарь у воды. Пусть следующий путник увидит берег издалека. Дома он поставил чайник, вытряхнул песок из кармана и понял, что за вечер ни разу не вспомнил, как собирался просто пораньше лечь спать.''';
    round.status = PetRoundStatus.ready;
    round.result = {
      'story': {'title': title, 'text': text},
    };
    _record(
      'story',
      round.data['id'] as String,
      title,
      text,
      roundId: round.id,
    );
  }

  PetAlbum album(int? before) {
    for (final round in _rounds) {
      _updateStory(round);
    }
    final selected = _album
        .where((entry) => before == null || (entry['id'] as int) < before)
        .take(31)
        .toList();
    return PetAlbum.fromJson({
      'entries': selected.take(30).toList(),
      if (selected.length > 30) 'next_before': selected[29]['id'],
    });
  }

  void setShelf(int id, bool onShelf) {
    final entry = _album
        .where((entry) => entry['id'] == id && entry['kind'] == 'souvenir')
        .firstOrNull;
    if (entry == null) {
      throw const AppError('Запись больше недоступна.', status: 404);
    }
    entry['on_shelf'] = onShelf;
  }
}

final class _DemoRound {
  _DemoRound(this.id, this.game, this.mode, this.data, this.day, this.version);

  final int id;
  final PetGame game;
  final PetQuizMode? mode;
  final Json data;
  final String? day;
  final int version;
  final moves = <({bool partner, List<PetAnswer> answers})>[];
  PetRoundStatus status = PetRoundStatus.generating;
  DateTime? generationAt;
  Json? result;

  List<Json> get chapters => (data['chapters'] as List? ?? []).cast<Json>();
  int get turn => moves.length + 1;
  int get turnCount => game.isJourney ? chapters.length * 2 : 2;
  bool get complete => turn > turnCount;
  List<String> get choices => [
    for (final move in moves) move.answers.first.optionId!,
  ];

  List<Json> _cardData(int turn) {
    if (game.isJourney) {
      final chapter = chapters[(turn - 1) ~/ 2];
      return [
        turn.isOdd
            ? chapter['first'] as Json
            : (chapter['second'] as Json)[choices[turn - 2]] as Json,
      ];
    }
    final list = data['blocks'] == null
        ? data['cards'] as List
        : (data['blocks'] as List)[turn - 1] as List;
    return list.cast<Json>();
  }

  List<PetCard> cardsFor(int turn) => [
    for (final card in _cardData(turn)) PetCard.fromJson(card),
  ];

  Json summary() => {
    'id': id,
    'kind': game.name,
    'content_id': data['id'],
    'content_version': version,
    'title': data['title'],
    'day': day,
    if (mode != null) 'mode': mode!.code,
    'status': !complete
        ? 'open'
        : game == PetGame.story
        ? status.code
        : 'ready',
    'current_turn': complete ? null : turn,
    'can_play': !complete && (turn.isOdd || moves.last.partner),
  };

  Json view() {
    final summary = this.summary();
    final roundReady = summary['status'] == 'ready';
    final ownTurn = moves.lastIndexWhere((move) => !move.partner) + 1;
    final cardData =
        !complete && (summary['can_play'] == true || game.isJourney)
        ? _cardData(turn)
        : roundReady && !game.isJourney
        ? [..._cardData(1), if (data['blocks'] != null) ..._cardData(2)]
        : ownTurn != 0
        ? _cardData(ownTurn)
        : const [];
    final chapterIndex = game.isJourney
        ? (complete ? chapters.length - 1 : (turn - 1) ~/ 2)
        : 0;
    final chapter = game.isJourney ? chapters[chapterIndex] : null;
    final arrival = chapterIndex > 0
        ? (chapter?['arrive'] as Json? ?? {})[choices[chapterIndex * 2 - 1]]
              as String?
        : null;
    return {
      ...summary,
      'premise': data['premise'],
      'chapter_id': chapter?['id'],
      'chapter_title': chapter?['title'],
      'scene': chapter == null ? null : [?arrival, chapter['scene']].join(' '),
      'cards': cardData,
      'moves': [
        for (final (i, move) in moves.indexed)
          {
            'turn': i + 1,
            'by_me': !move.partner,
            if (game.isJourney ||
                (game == PetGame.story && roundReady) ||
                (!move.partner && (game != PetGame.quiz || !complete)))
              'answers': [for (final answer in move.answers) answer.toJson()],
          },
      ],
      'result': result,
      'can_retry_generation': status == PetRoundStatus.generationFailed,
    };
  }

  Json quizResult() {
    final first = moves.first.answers;
    final second = moves.last.answers;
    if (mode == PetQuizMode.buildEvening) {
      if (first.single.skipped || second.single.skipped) return {};
      return {
        'plan_card':
            (data['ideas']
                as Json)['${first.single.optionId}|${second.single.optionId}'],
      };
    }
    final mine = moves.first.partner ? second : first;
    final other = moves.first.partner ? first : second;
    final compared = <Json>[];
    for (final (i, own) in mine.indexed) {
      final partner = other[i];
      if (own.skipped || partner.skipped) continue;
      compared.add({
        'card_id': own.cardId,
        'my_option_id': own.optionId,
        'partner_option_id': partner.optionId,
        if (mode == PetQuizMode.guessChoice) ...{
          'my_guess_id': own.guessId,
          'partner_guess_id': partner.guessId,
          'my_correct': own.guessId == partner.optionId,
          'partner_correct': partner.guessId == own.optionId,
        },
      });
    }
    return {
      'quiz': {
        'compared': compared.length,
        'matches': compared
            .where(
              (answer) => answer['my_option_id'] == answer['partner_option_id'],
            )
            .length,
        'my_correct': compared
            .where((answer) => answer['my_correct'] == true)
            .length,
        'partner_correct': compared
            .where((answer) => answer['partner_correct'] == true)
            .length,
        'cards': compared,
      },
    };
  }
}
