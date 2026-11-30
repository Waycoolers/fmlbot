import 'dart:async';

import 'package:flutter/material.dart';

import 'demo_service.dart';
import 'fml_service.dart';
import 'models.dart';
import 'pet_catalog.dart';
import 'pet_memories.dart';
import 'pet_models.dart';
import 'pet_turn_forms.dart';
import 'pet_visual.dart';
import 'plans_page.dart';
import 'ui.dart';

class PetGamePage extends StatefulWidget {
  const PetGamePage({
    super.key,
    required this.service,
    required this.state,
    required this.game,
    this.roundId,
    this.initialRound,
    required this.changed,
    this.quizViewed,
  });

  final FmlService service;
  final PetState state;
  final PetGame game;
  final int? roundId;
  final PetRound? initialRound;
  final ValueChanged<PetState> changed;
  final ValueChanged<int>? quizViewed;

  @override
  State<PetGamePage> createState() => _PetGamePageState();
}

class _PetGamePageState extends State<PetGamePage> with WidgetsBindingObserver {
  late PetState _state = widget.state;
  late int? _roundId = widget.roundId;
  late PetRound? _round = widget.initialRound;
  Future<void>? _reading;
  late final Timer _refreshTimer;
  bool _busy = false;
  bool _planSaved = false;
  int _earned = 0;
  String? _readError;
  String? _actionError;
  Future<PetState> Function()? _retry;
  int? _reportedQuiz;
  late final Future<Json> _catalog = loadPetDemoCatalog();

  PetPair get _pair => widget.state.pair!;
  int get _petId => widget.state.pet!.id;
  bool get _samePet => _pair.matches(_state.pair) && _state.pet?.id == _petId;
  DemoService? get _demo =>
      widget.service is DemoService ? widget.service as DemoService : null;
  bool get _visible {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return (lifecycle == null || lifecycle == AppLifecycleState.resumed) &&
        (ModalRoute.of(context)?.isCurrent ?? true);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
    _refreshTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_visible) unawaited(_refresh());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (mounted && _visible) unawaited(_refresh());
    });
    binding.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _refreshTimer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refresh() {
    if (_busy) return Future<void>.value();
    return _reading ??= _fetch().whenComplete(() => _reading = null);
  }

  Future<void> _fetch() async {
    final target = _roundId;
    try {
      final next = await widget.service.petState();
      if (!mounted) return;
      final same = _pair.matches(next.pair) && _petId == next.pet?.id;
      PetRound? round;
      if (same && target != null) {
        try {
          round = await widget.service.petRound(_petId, target);
        } on AppError catch (error) {
          if (error.code != 'pet_round_changed') rethrow;
          if (mounted && _roundId == target) {
            setState(() {
              _roundId = null;
              _round = null;
              _actionError = error.message;
              _retry = null;
            });
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _state = next;
        _readError = null;
        if (_roundId == target) _round = round;
        if (!same) {
          _roundId = null;
          _round = null;
          _retry = null;
        }
      });
      widget.changed(next);
    } catch (error) {
      if (mounted) setState(() => _readError = errorMessage(error));
    }
  }

  Future<void> _act(Future<PetState> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _actionError = null;
      _retry = null;
      _earned = 0;
    });
    try {
      await _reading;
      if (!mounted) return;
      final next = await action();
      if (!mounted) return;
      setState(() {
        _state = next;
        _readError = null;
        _earned = next.starsAwarded;
        if (next.round case final PetRound round) {
          _roundId = round.id;
          _round = round;
        }
      });
      widget.changed(next);
    } catch (error) {
      if (!mounted) return;
      final status = error is AppError ? error.status : null;
      if (status == 409) await _fetch();
      if (!mounted) return;
      setState(() {
        _actionError = errorMessage(error);
        if (status == null || status >= 500 || status == 429) _retry = action;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSaved(int id) async {
    if (_busy) return;
    await _reading;
    if (!mounted) return;
    setState(() {
      _roundId = id;
      _round = null;
      _actionError = null;
      _retry = null;
      _planSaved = false;
      _earned = 0;
    });
    await _refresh();
  }

  Future<void> _saveIdea(PetRound round, PlanCard card) async {
    if (_busy || _planSaved) return;
    setState(() => _busy = true);
    try {
      final service = widget.service;
      final profile = await service.me();
      if (!mounted) return;
      if (profile.partnerId != _pair.partnerId ||
          profile.pairVersion != _pair.version) {
        throw const AppError('Связь с партнёром изменилась.');
      }
      final sent = await proposePlanCard(
        context,
        service,
        profile,
        card,
        draftId: round.id.toRadixString(16).padLeft(16, '0'),
      );
      if (sent && mounted) {
        setState(() => _planSaved = true);
      }
    } catch (error) {
      if (mounted) notify(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) await _refresh();
  }

  Future<void> _openAlbum(int roundId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PetMemoriesPage(
          service: widget.service,
          state: _state,
          roundId: roundId,
          changed: widget.changed,
        ),
      ),
    );
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.game.title)),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_actionError case final String error)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: PetCardPanel(
                    color: Palette.paleRose,
                    children: [
                      Semantics(liveRegion: true, child: ErrorText(error)),
                      if (_retry case final retry?)
                        OutlinedButton(
                          onPressed: _busy ? null : () => _act(retry),
                          child: const Text('Повторить отправку'),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      if (_state.players case final players? when _samePet)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: PairAvatars(
                              players.me,
                              players.partner,
                              service: widget.service,
                            ),
                          ),
                        ),
                      if (_readError case final String error)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: EmptyState(
                            Icons.cloud_off_outlined,
                            'Не удалось обновить',
                            error,
                            action: OutlinedButton(
                              onPressed: _busy ? null : _refresh,
                              child: const Text('Повторить'),
                            ),
                          ),
                        ),
                      if (_earned > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: StatusLabel(
                              '+$_earned ★ в общей копилке',
                              positive: true,
                            ),
                          ),
                        ),
                      ..._body(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _body() {
    if (!_samePet) {
      return [
        const EmptyState(
          Icons.pets_outlined,
          'Домик изменился',
          'Вернитесь в домик за актуальным состоянием.',
        ),
      ];
    }
    final pet = _state.pet!;
    if (widget.game.isMission) {
      final mission = pet.mission;
      return mission?.game == widget.game
          ? _mission(mission!)
          : [
              const EmptyState(
                Icons.today_outlined,
                'Сегодня другое задание',
                'Откройте в домике предложение нового игрового дня.',
              ),
            ];
    }
    if (_round case final PetRound round) return _roundBody(round);
    if (_roundId != null) {
      return [
        if (_readError == null)
          const Center(child: CircularProgressIndicator()),
      ];
    }
    final home = pet.home;
    return home == null ? [] : _offers(home);
  }

  List<Widget> _offers(PetHome home) {
    final saved = home.rounds
        .where((round) => round.game == widget.game)
        .toList();
    final offer = home.offers
        .where((offer) => offer.game == widget.game)
        .firstOrNull;
    return [
      if (offer != null)
        PetCardPanel(
          color: Palette.paleSand,
          children: [
            Text(offer.title, style: titleStyle(25)),
            if (offer.mode case final PetQuizMode mode
                when mode.title != offer.title)
              Text(mode.title, style: mutedText),
            if (offer.roundId case final int id)
              FilledButton(
                onPressed: _busy ? null : () => _openSaved(id),
                child: const Text('Открыть раунд'),
              )
            else if (offer.available)
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _act(
                        () =>
                            widget.service.startPetRound(_pair, _petId, offer),
                      ),
                child: const Text('Начать'),
              )
            else
              Text(
                offer.reason == 'quiz_open'
                    ? 'Сначала завершите открытый квиз.'
                    : 'Откроется позже.',
                style: mutedText,
              ),
          ],
        ),
      for (final round in saved.where((round) => round.id != offer?.roundId))
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Surface(
            onTap: _busy ? null : () => _openSaved(round.id),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(round.title),
              subtitle: Text(petRoundStatus(round, today: home.day)),
              trailing: const Icon(Icons.chevron_right_rounded),
            ),
          ),
        ),
      if (offer == null && saved.isEmpty)
        const EmptyState(
          Icons.today_outlined,
          'Пока нет предложения',
          'Следующее предложение появится в домике.',
        ),
      if (widget.game == PetGame.quiz &&
          home.decks.any((deck) => deck.available)) ...[
        const SizedBox(height: 12),
        PetCardPanel(
          children: [
            Text('Открытые колоды', style: titleStyle(23)),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final deck in home.decks)
                  if (deck.available)
                    StatusLabel(
                      '${deck.title}${deck.adultOnly ? ' · 18+' : ''}',
                    ),
              ],
            ),
          ],
        ),
      ],
    ];
  }

  List<Widget> _mission(PetMission mission) {
    final demo = _demo;
    final dinner = mission.dinner;
    return [
      if (dinner != null &&
          (dinner.compose == null || dinner.compose?.plate != null)) ...[
        PetDinnerPlate(
          mission,
          service: widget.service,
          players: _state.players,
        ),
        const SizedBox(height: 12),
      ],
      if (mission.completed)
        PetCardPanel(
          color: Palette.paleSand,
          children: [
            if (mission.dinner?.compose == null)
              Text(
                mission.game == PetGame.dinner
                    ? 'Лисёнок попробовал ужин'
                    : 'Колыбельная прозвучала',
                style: titleStyle(22),
              ),
            Text('Заработано ${mission.starsEarned} ★'),
          ],
        )
      else if (mission.canPlay)
        PetMissionTurn(
          key: ValueKey((mission.day, mission.variantId, mission.turn)),
          mission: mission,
          busy: _busy,
          send: (answer) => _act(
            () => widget.service.playPetMission(_pair, _petId, mission, answer),
          ),
        )
      else
        _waiting(switch (mission.game) {
          PetGame.dinner when dinner?.compose != null =>
            'Партнёр увидит тарелку и выберет способ приготовления и добавку.',
          PetGame.dinner => 'Партнёр увидит тарелку и подсказку для добавки.',
          _ => 'Партнёр повторит вашу мелодию.',
        }),
      if (demo != null &&
          !mission.completed &&
          (!mission.canPlay || mission.turn == 1)) ...[
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => _act(() => demo.demoPetMission(_state, mission)),
          child: Text(mission.canPlay ? 'Начать за партнёра' : 'Ход партнёра'),
        ),
      ],
    ];
  }

  List<Widget> _roundBody(PetRound round) {
    final home = _state.pet?.home;
    final demo = _demo;
    final formKey = ValueKey((
      round.id,
      round.turn,
      round.cards.map((card) => card.id).join('|'),
    ));
    if (round.game == PetGame.story &&
        round.status == PetRoundStatus.ready &&
        round.result?.story != null) {
      return [_result(round)];
    }
    return [
      if (round.game.isJourney) ...[
        PetLandscape(round),
        const SizedBox(height: 10),
      ],
      PetCardPanel(
        color: Palette.paleSand,
        children: [
          Text(round.chapterTitle ?? round.title, style: titleStyle(25)),
          if (round.status == PetRoundStatus.open && round.canPlay ||
              round.status == PetRoundStatus.ready)
            Text(petRoundStatus(round, today: home?.day), style: mutedText),
          if (round.mode case final PetQuizMode mode
              when mode.title != round.title)
            Text(mode.title, style: mutedText),
          if (round.premise case final String premise) Text(premise),
          if (round.scene case final String scene) Text(scene),
        ],
      ),
      if (!round.game.isJourney &&
          round.status == PetRoundStatus.open &&
          round.moves.isNotEmpty) ...[
        const SizedBox(height: 10),
        PetCardPanel(
          children: [
            for (final move in round.moves)
              _player(
                move.byMe,
                detail: move.byMe
                    ? 'Твои ответы сохранены'
                    : 'Ответы сохранены',
                complete: true,
              ),
            if (!round.canPlay)
              _player(false, detail: 'Ожидаем ответы', complete: false),
          ],
        ),
      ],
      if (round.game.isJourney && round.moves.isNotEmpty) ...[
        const SizedBox(height: 10),
        FutureBuilder<Json>(
          future: _catalog,
          builder: (context, snapshot) => PetCardPanel(
            children: [
              Text('Ваши выборы', style: titleStyle(20)),
              for (final move in round.moves)
                for (final answer in move.answers)
                  _player(
                    move.byMe,
                    detail: snapshot.hasData
                        ? petJourneyOption(
                                snapshot.data!,
                                round,
                                move,
                                answer,
                              ) ??
                              'Выбор сделан'
                        : 'Выбор сделан',
                  ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      switch (round.status) {
        PetRoundStatus.open when !round.canPlay => _waiting(
          round.game == PetGame.story
              ? 'Твои детали сохранены. Партнёр сможет закончить сказку и завтра.'
              : 'Твой выбор сохранён. Когда партнёр ответит, экран обновится.',
        ),
        PetRoundStatus.open when round.game == PetGame.story => PetStoryTurn(
          key: formKey,
          cards: round.cards,
          busy: _busy,
          send: (answers) => _play(round, answers),
        ),
        PetRoundStatus.open when round.game == PetGame.quiz => PetQuizTurn(
          key: formKey,
          round: round,
          busy: _busy,
          send: (answers) => _play(round, answers),
        ),
        PetRoundStatus.open =>
          round.cards.firstOrNull == null
              ? const Text('Сцена пока недоступна.')
              : PetJourneyTurn(
                  key: formKey,
                  card: round.cards.first,
                  busy: _busy,
                  send: (answers) => _play(round, answers),
                ),
        PetRoundStatus.generating => PetCardPanel(
          children: [
            Text('Собираем сказку', style: titleStyle(23)),
            const LinearProgressIndicator(),
            const Text(
              'Оба хода сохранены. Готовый текст появится здесь и в альбоме.',
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('В домик'),
            ),
          ],
        ),
        PetRoundStatus.generationFailed => PetCardPanel(
          children: [
            Text('Сказка пока не сложилась', style: titleStyle(23)),
            const Text('Ваши детали сохранены.'),
            FilledButton(
              onPressed: !_busy && round.canRetryGeneration
                  ? () => _act(
                      () =>
                          widget.service.retryPetStory(_pair, _petId, round.id),
                    )
                  : null,
              child: const Text('Повторить генерацию'),
            ),
          ],
        ),
        PetRoundStatus.ready => _result(round),
      },
      if (demo != null &&
          round.status == PetRoundStatus.open &&
          (!round.canPlay || round.turn?.isOdd == true)) ...[
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => _act(() => demo.demoPetRound(_state, round)),
          child: Text(round.canPlay ? 'Начать за партнёра' : 'Ход партнёра'),
        ),
      ],
    ];
  }

  Widget _waiting(String text) => EmptyState(
    Icons.hourglass_bottom_rounded,
    'Ждём партнёра',
    text,
    action: OutlinedButton(
      onPressed: _busy ? null : _refresh,
      child: const Text('Обновить'),
    ),
  );

  void _play(PetRound round, List<PetAnswer> answers) => unawaited(
    _act(() => widget.service.playPetRound(_pair, _petId, round, answers)),
  );

  Widget _result(PetRound round) {
    final result = round.result;
    final story = result?.story;
    final quiz = result?.quiz;
    final plan = result?.planCard;
    final outcome = result?.outcome;
    if (round.game == PetGame.quiz && _reportedQuiz != round.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_visible || _reportedQuiz == round.id) return;
        _reportedQuiz = round.id;
        widget.quizViewed?.call(round.id);
      });
    }
    return PetCardPanel(
      children: [
        if (story != null) ...[
          Text(story.title, style: titleStyle(26)),
          PetStoryText(story.text),
          OutlinedButton(
            onPressed: () => _openAlbum(round.id),
            child: const Text('Открыть в альбоме'),
          ),
        ] else if (outcome != null) ...[
          Text(outcome.title, style: titleStyle(26)),
          Text(outcome.text),
          Center(child: PetKeepsake(outcome.souvenirId, size: 100)),
          Text(
            outcome.souvenirTitle,
            textAlign: TextAlign.center,
            style: titleStyle(20),
          ),
          OutlinedButton(
            onPressed: () => _openAlbum(round.id),
            child: const Text('Открыть в альбоме'),
          ),
        ] else if (plan != null) ...[
          Text(plan.title, style: titleStyle(24)),
          Text('${plan.duration} мин · ${plan.cost}', style: mutedText),
          Text(plan.preparation),
          for (final step in plan.steps) Text('• $step'),
          if (plan.backup.isNotEmpty) Text(plan.backup, style: mutedText),
          if (_planSaved)
            Semantics(
              liveRegion: true,
              child: const Text(
                'Идея сохранена. Партнёр увидит предложение в разделе «Время вместе».',
                style: mutedText,
              ),
            )
          else
            FilledButton(
              onPressed: _busy ? null : () => _saveIdea(round, plan),
              child: const Text('Сохранить во «Время вместе»'),
            ),
        ] else if (quiz != null) ...[
          Text(
            quiz.compared == 0
                ? 'Нет вопросов с двумя ответами'
                : '${quiz.matches} совпадений из ${quiz.compared}',
            style: titleStyle(24),
          ),
          if (round.mode == PetQuizMode.guessChoice && quiz.compared > 0) ...[
            _player(
              true,
              detail: 'Верных догадок: ${quiz.mineCorrect}',
              size: 32,
            ),
            _player(
              false,
              detail: 'Верных догадок: ${quiz.partnerCorrect}',
              size: 32,
            ),
          ],
          for (final compared in quiz.cards) ..._compared(round, compared),
        ] else ...[
          Text(
            round.game == PetGame.quiz ? 'Квиз завершён' : 'Дело завершено',
            style: titleStyle(23),
          ),
          if (round.mode == PetQuizMode.buildEvening)
            const Text('Идея появляется, когда оба выбирают свой вариант.'),
        ],
      ],
    );
  }

  List<Widget> _compared(PetRound round, PetComparedCard compared) {
    final card = round.cards
        .where((item) => item.id == compared.id)
        .firstOrNull;
    String label(String? option) => card?.labelFor(option) ?? 'Вариант ответа';
    return [
      const Divider(),
      if (card != null) Text(card.text, style: titleStyle(18)),
      _player(
        true,
        detail: [
          label(compared.mine),
          if (compared.myGuess != null)
            'Догадка · ${label(compared.myGuess)}${compared.myCorrect == true ? ' ✓' : ''}',
        ].join('\n'),
        complete: compared.myGuess == null ? null : compared.myCorrect,
        size: 32,
      ),
      _player(
        false,
        detail: [
          label(compared.partner),
          if (compared.partnerGuess != null)
            'Догадка · ${label(compared.partnerGuess)}${compared.partnerCorrect == true ? ' ✓' : ''}',
        ].join('\n'),
        complete: compared.partnerGuess == null
            ? null
            : compared.partnerCorrect,
        size: 32,
      ),
    ];
  }

  Widget _player(
    bool byMe, {
    String? detail,
    bool? complete,
    double size = 28,
  }) => PetPlayerLine(
    byMe ? _state.players?.me : _state.players?.partner,
    fallback: byMe ? 'Ты' : 'Партнёр',
    service: widget.service,
    detail: detail,
    complete: complete,
    size: size,
  );
}

String petRoundStatus(PetRound round, {String? today}) =>
    switch (round.status) {
      PetRoundStatus.open
          when round.canPlay &&
              round.day != null &&
              today != null &&
              round.day != today =>
        'Твой ход · незавершённое дело с прошлого дня',
      PetRoundStatus.open when round.canPlay => 'Твой ход',
      PetRoundStatus.open => 'Ждём партнёра',
      PetRoundStatus.generating => 'Собираем сказку',
      PetRoundStatus.generationFailed => 'Можно повторить генерацию',
      PetRoundStatus.ready =>
        round.game == PetGame.story ? 'Сказка готова' : 'Готово',
    };
