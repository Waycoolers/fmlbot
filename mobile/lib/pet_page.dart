import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'demo_decks_page.dart';
import 'demo_service.dart';
import 'fml_service.dart';
import 'models.dart';
import 'pet_game_page.dart';
import 'pet_memories.dart';
import 'pet_models.dart';
import 'pet_scene.dart';
import 'pet_turn_forms.dart';
import 'pet_visual.dart';
import 'ui.dart';

class PetPage extends StatefulWidget {
  const PetPage({
    super.key,
    required this.service,
    this.demoPartnerMove,
    this.openPairing,
    this.active = true,
  });

  final FmlService service;
  final Future<PetState> Function(PetState)? demoPartnerMove;
  final Future<void> Function()? openPairing;
  final bool active;

  @override
  State<PetPage> createState() => _PetPageState();
}

enum _DemoAction { nextDay, decks }

class _PetPageState extends State<PetPage> with WidgetsBindingObserver {
  static const _storage = FlutterSecureStorage();

  final _scroll = ScrollController();
  PetState? _state;
  Future<void>? _reading;
  String? _loadError;
  String? _writeError;
  Future<PetState> Function()? _retry;
  bool _writing = false;
  Completer<void>? _writeInFlight;
  bool _foreground = true;
  bool _shopOpen = false;
  bool _evening = false;
  bool _ballReturned = false;
  bool _wokeUp = false;
  int? _hatching;
  int? _playedHatch;
  int _pat = 0;
  PetCareResult? _reaction;
  Timer? _reactionTimer;
  Timer? _patTimer;
  Timer? _wakeTimer;
  String? _roomKey;
  int? _viewedQuiz;
  String? _viewedGrowth;
  bool _knowsStroke = false;
  bool _readingHistory = false;
  late final Timer _poll;

  bool get _visible =>
      widget.active &&
      _foreground &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    unawaited(_reload());
    _poll = Timer.periodic(const Duration(seconds: 6), (_) {
      if (_visible) unawaited(_reload());
    });
  }

  @override
  void didUpdateWidget(covariant PetPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
      unawaited(_reload());
    }
    if (!widget.active) _hatching = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    setState(() {
      _foreground = foreground;
      if (!foreground) _hatching = null;
    });
    if (!foreground) return;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (mounted && _visible) unawaited(_reload());
    });
    binding.ensureVisualUpdate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll.cancel();
    _reactionTimer?.cancel();
    _patTimer?.cancel();
    _wakeTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() {
    if (_writing) return Future<void>.value();
    return _reading ??= _read().whenComplete(() {
      _reading = null;
    });
  }

  Future<void> _read() async {
    try {
      final state = await widget.service.petState();
      if (mounted) _accept(state);
    } catch (error) {
      if (mounted) setState(() => _loadError = errorMessage(error));
    }
  }

  void _accept(PetState state) {
    final result = state.careResult;
    final service = widget.service;
    final pet = state.pet;
    final pair = state.pair;
    final roomKey = pet == null || pair == null
        ? null
        : 'fml.pet.${service is FmlApi ? service.backend.api : 'demo'}.'
              '${state.players?.me.id}.${pair.partnerId}.${pair.version}.${pet.id}';
    final newRoom = roomKey != _roomKey;
    setState(() {
      if (newRoom) {
        _roomKey = roomKey;
        _viewedQuiz = null;
        _viewedGrowth = null;
        _knowsStroke = false;
        _readingHistory =
            roomKey != null && service is FmlApi && state.players != null;
        _hatching = null;
        _playedHatch = null;
        _pat = 0;
        _reaction = null;
        _shopOpen = false;
        _evening = false;
        _ballReturned = false;
        _wokeUp = false;
        _retry = null;
        _writeError = null;
        _reactionTimer?.cancel();
        _patTimer?.cancel();
        _wakeTimer?.cancel();
      }
      _state = state;
      _loadError = null;
      if (pet?.home?.resting == true) {
        _ballReturned = false;
        _wokeUp = false;
      }
      if (result != null && result.starsAwarded > 0) {
        _reaction = result;
        _reactionTimer?.cancel();
        _reactionTimer = Timer(const Duration(seconds: 2), () {
          setState(() => _reaction = null);
        });
      }
    });
    if (newRoom && _readingHistory) unawaited(_restoreRoomHistory(roomKey!));
    if (!_knowsStroke && pet?.home?.care.mine == true) {
      _knowsStroke = true;
      _remember('stroke', '1');
    }
  }

  Future<void> _restoreRoomHistory(String key) async {
    try {
      final (quiz, growth, stroke) = await (
        _storage.read(key: '$key.quiz'),
        _storage.read(key: '$key.growth'),
        _storage.read(key: '$key.stroke'),
      ).wait;
      if (!mounted || _roomKey != key) return;
      setState(() {
        _viewedQuiz ??= int.tryParse(quiz ?? '');
        _viewedGrowth ??= growth;
        _knowsStroke = _knowsStroke || stroke == '1';
      });
    } on Exception {
      // The room still works if local preferences are unavailable.
    } finally {
      if (mounted && _roomKey == key) setState(() => _readingHistory = false);
    }
  }

  Future<void> _remember(String property, String value) async {
    final key = _roomKey;
    if (key == null || widget.service is! FmlApi || _state?.players == null) {
      return;
    }
    try {
      await _storage.write(key: '$key.$property', value: value);
    } on Exception {
      // The current session keeps its in-memory preference.
    }
  }

  Future<void> _write(Future<PetState> Function() operation) async {
    if (_writing) return;
    final completion = _writeInFlight = Completer<void>();
    setState(() {
      _writing = true;
      _retry = null;
      _writeError = null;
    });
    try {
      // A read started before the write must not overwrite its response.
      await _reading;
      if (!mounted) return;
      final updated = await operation();
      if (mounted) _accept(updated);
    } finally {
      if (mounted) setState(() => _writing = false);
      _writeInFlight = null;
      completion.complete();
    }
  }

  Future<bool> _act(Future<PetState> Function() operation) async {
    if (_writing) return false;
    try {
      await _write(operation);
      return true;
    } catch (error) {
      if (!mounted) return false;
      final status = error is AppError ? error.status : null;
      if (status == null || status >= 500 || status == 429) {
        setState(() {
          _writeError = errorMessage(error);
          _retry = operation;
        });
      }
      notify(context, errorMessage(error));
      await _reload();
      return false;
    }
  }

  void _watchHatch(PetPair pair, int id) {
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _playedHatch = id);
      unawaited(_act(() => widget.service.seePetHatch(pair, id)));
    } else {
      setState(() => _hatching = id);
    }
  }

  void _reactToStroke() {
    setState(() => _pat++);
    _patTimer?.cancel();
    _patTimer = Timer(const Duration(milliseconds: 550), () {
      if (mounted) setState(() => _pat = 0);
    });
  }

  Future<void> _stroke(
    PetPair pair,
    int id,
    String day, {
    PetCare? legacy,
  }) async {
    final key = _roomKey;
    while (_writeInFlight != null) {
      await _writeInFlight!.future;
      if (!mounted || _roomKey != key) return;
    }
    final wasResting = _state?.pet?.home?.resting == true;
    final accepted = await _act(
      () => legacy == null
          ? widget.service.strokePet(pair, id, day)
          : widget.service.careForPet(
              pair,
              id,
              PetCareAction.stroke,
              legacy.day,
            ),
    );
    if (mounted &&
        accepted &&
        wasResting &&
        _state?.pet?.id == id &&
        _state?.pet?.home?.resting == false) {
      setState(() => _wokeUp = true);
      _wakeTimer?.cancel();
      _wakeTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _wokeUp = false);
      });
    }
  }

  void _finishHatching(PetPair pair, int id) {
    if (!mounted || _hatching != id) return;
    final visible = _visible;
    setState(() {
      _hatching = null;
      if (visible) _playedHatch = id;
    });
    if (visible) unawaited(_act(() => widget.service.seePetHatch(pair, id)));
  }

  Future<void> _editName(PetPair pair, CouplePet pet) async {
    var name = '';
    await openEditor(
      context,
      FormPage(
        title: 'Имя питомца',
        action: 'Сохранить имя',
        submit: () =>
            _write(() => widget.service.renamePet(pair, pet.id, name)),
        children: [
          TextFormField(
            initialValue: pet.hatch?.name,
            autofocus: true,
            maxLength: 40,
            decoration: const InputDecoration(labelText: 'Имя'),
            validator: validatePetName,
            onSaved: (text) => name = text!.trim(),
          ),
        ],
      ),
    );
    if (mounted) await _reload();
  }

  Future<void> _buy(PetPair pair, int id, PetShopItem item) async {
    final accepted = await confirm(
      context,
      item.kind.title,
      'Потратить ${item.price} ★ из общей копилки? После покупки останется ${(_state?.pet?.balance ?? item.price) - item.price} ★.',
      'Подтвердить покупку',
    );
    if (mounted && accepted) {
      await _act(() => widget.service.buyPetItem(pair, id, item.kind));
    }
  }

  Future<void> _shopDetails(PetPair pair, int id, PetShopItem item) async {
    final buy = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.kind.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Center(
                child: SizedBox.square(
                  dimension: 108,
                  child: PetPicture(item.kind.code),
                ),
              ),
              Text(item.kind.description),
              Text('${item.price} ★'),
              if (item.purchased) const StatusLabel('Куплено', positive: true),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
          if (!item.purchased)
            FilledButton(
              onPressed: item.canBuy
                  ? () => Navigator.pop(context, true)
                  : null,
              child: const Text('Купить'),
            ),
        ],
      ),
    );
    if (mounted &&
        buy == true &&
        _state?.pet?.id == id &&
        pair.matches(_state?.pair)) {
      final current = _state!.pet!.shop
          .where((entry) => entry.kind == item.kind)
          .firstOrNull;
      if (current != null && current.canBuy && !current.purchased) {
        await _buy(pair, id, current);
      }
    }
  }

  Future<void> _openGame(PetState state, PetGame game, {int? roundId}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PetGamePage(
          service: widget.service,
          state: state,
          game: game,
          roundId: roundId,
          changed: (next) {
            if (mounted) _accept(next);
          },
          quizViewed: (id) {
            if (!mounted ||
                _state?.pet?.id != state.pet?.id ||
                state.pair?.matches(_state?.pair) != true ||
                (_viewedQuiz ?? 0) >= id) {
              return;
            }
            setState(() => _viewedQuiz = id);
            unawaited(_remember('quiz', '$id'));
          },
        ),
      ),
    );
    if (mounted) await _reload();
  }

  Future<void> _openMemories(PetState state, {required bool shelf}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PetMemoriesPage(
          service: widget.service,
          state: state,
          shelf: shelf,
          changed: (next) {
            if (mounted) _accept(next);
          },
          openRound: (id) async {
            final round = await widget.service.petRound(state.pet!.id, id);
            if (mounted) await _openGame(state, round.game, roundId: id);
          },
        ),
      ),
    );
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Домик'),
      actions: [
        if (_state?.pet case final CouplePet pet)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: StatusLabel(
                '${pet.balance} ★',
                key: const ValueKey('pet-balance'),
              ),
            ),
          ),
        if (widget.service is DemoService)
          PopupMenuButton<_DemoAction>(
            tooltip: 'Настройки деморежима',
            enabled: !_writing,
            onSelected: (action) {
              if (action == _DemoAction.decks) {
                Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const DemoDecksPage()),
                );
                return;
              }
              final demo = widget.service as DemoService;
              if (_state case final PetState state
                  when state.pet?.home != null) {
                _act(() => demo.demoNextPetDay(state));
              }
            },
            itemBuilder: (_) => [
              if (_state?.pet?.home != null)
                const PopupMenuItem(
                  value: _DemoAction.nextDay,
                  child: Text('Следующий игровой день'),
                ),
              const PopupMenuItem(
                value: _DemoAction.decks,
                child: Text('Все колоды'),
              ),
            ],
          ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              physics: const AlwaysScrollableScrollPhysics(),
              children: _content(),
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _content() {
    final state = _state;
    final error = _loadError;
    return [
      if (_writeError case final String error) ...[
        PetCardPanel(
          color: Palette.paleRose,
          children: [
            ErrorText(error),
            if (_retry case final retry?)
              OutlinedButton(
                onPressed: _writing ? null : () => _act(retry),
                child: const Text('Повторить действие'),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      if (error != null) ...[
        EmptyState(
          Icons.cloud_off_outlined,
          'Не удалось обновить комнату',
          error,
          action: OutlinedButton(
            onPressed: _writing ? null : _reload,
            child: const Text('Повторить'),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (state != null)
        ...switch (state.stage) {
          PetStage.unpaired => [
            EmptyState(
              Icons.people_outline_rounded,
              'Питомец для двоих',
              'Подключите партнёра, чтобы вместе согреть яйцо.',
              action: FilledButton(
                onPressed: widget.openPairing == null
                    ? null
                    : () async {
                        await widget.openPairing!();
                        if (mounted) await _reload();
                      },
                child: const Text('Подключить партнёра'),
              ),
            ),
          ],
          PetStage.empty => [
            const PetHabitat(age: null, items: {}, shelf: [], animate: false),
            const SizedBox(height: 14),
            EmptyState(
              Icons.egg_alt_outlined,
              'Всё начнётся с яйца',
              'По одному согреву от каждого, и у вас появится питомец.',
              action: FilledButton(
                onPressed: _writing
                    ? null
                    : () => _act(() => widget.service.createPet(state.pair!)),
                child: const Text('Завести питомца'),
              ),
            ),
          ],
          PetStage.egg || PetStage.hatched => _room(state),
        }
      else if (error == null)
        const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
    ];
  }

  List<Widget> _room(PetState state) {
    final pair = state.pair!;
    final pet = state.pet!;
    final hatch = pet.hatch;
    final playing = _hatching == pet.id;
    final intro = hatch != null && !hatch.seen && _playedHatch != pet.id;
    final demoMove = widget.demoPartnerMove;
    final canAct = !_writing && !playing;
    final home = pet.home;
    final items = {
      for (final item in pet.shop)
        if (item.purchased) item.kind,
    };
    final resting = home?.resting == true;
    final lamp = items.contains(PetItemKind.starLamp);
    final bed = items.contains(PetItemKind.bed);
    final legacy = pet.legacyCare;
    final lastStory = home?.lastStory;
    final revealed = hatch != null && !intro && !playing;
    final ready = revealed && home != null;
    final stroke = !revealed
        ? null
        : home != null
        ? () => _stroke(pair, pet.id, home.day)
        : legacy != null
        ? () => _stroke(pair, pet.id, legacy.day, legacy: legacy)
        : null;
    final toggleLamp = canAct && revealed && lamp
        ? () => setState(() => _evening = !_evening)
        : null;
    final rest = canAct && ready && bed && !resting
        ? () => _act(() => widget.service.restPet(pair, pet.id))
        : null;
    final fetch =
        canAct && revealed && !resting && items.contains(PetItemKind.ball);
    final hatchFinished = playing ? () => _finishHatching(pair, pet.id) : null;
    return [
      if (ready) ...[_quiz(state, home), const SizedBox(height: 12)],
      if (hatch == null || hatch.appearance == 'purple_fox')
        PetHabitat(
          key: ValueKey(pet.id),
          age: hatch != null && (!intro || playing)
              ? home?.age ?? PetAge.baby
              : null,
          animate: _visible,
          evening: lamp && _evening,
          resting: resting,
          items: items,
          shelf: home?.shelf ?? const [],
          pat: _pat,
          onHatchFinished: hatchFinished,
          onStrokeMovement: stroke == null ? null : _reactToStroke,
          onStroke: stroke,
          canFetch: fetch,
          onFetchStarted: () => setState(() => _ballReturned = false),
          onFetchFinished: () => setState(() => _ballReturned = true),
          onLamp: toggleLamp,
          onRest: rest,
          onShelf: ready ? () => _openMemories(state, shelf: true) : null,
        )
      else
        PetScene(
          key: ValueKey(pet.id),
          species: intro && !playing ? null : hatch.species,
          animateWhenIdle: _visible && !resting,
          items: items,
          evening: lamp && _evening,
          resting: resting,
          reaction: _reaction,
          pat: _pat,
          onHatchFinished: hatchFinished,
          onStrokeMovement: stroke == null ? null : _reactToStroke,
          onStroke: stroke,
          canFetch: fetch,
          onFetchStarted: () => setState(() => _ballReturned = false),
          onFetchFinished: () => setState(() => _ballReturned = true),
          onLamp: toggleLamp,
          onRest: rest,
        ),
      const SizedBox(height: 10),
      if (hatch == null || intro)
        _WarmthCard(
          egg: pet.egg,
          hatched: hatch != null,
          playing: playing,
          warm: canAct && !pet.egg.warmedByMe
              ? () => _act(() => widget.service.warmPet(pair, pet.id))
              : null,
          watch: canAct ? () => _watchHatch(pair, pet.id) : null,
          demoWarm:
              demoMove != null && hatch == null && !pet.egg.warmedByPartner
              ? () => _act(() => demoMove(state))
              : null,
          demoEnabled: canAct,
        )
      else ...[
        PetCardPanel(
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        hatch.name ?? hatch.species.title,
                        style: titleStyle(24),
                      ),
                      if (home != null) StatusLabel(home.age.title),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: hatch.name == null ? 'Дать имя' : 'Изменить имя',
                  onPressed: canAct ? () => _editName(pair, pet) : null,
                  icon: const Icon(Icons.edit_outlined, color: Palette.plum),
                ),
              ],
            ),
            if (home != null) ...[
              if (resting)
                const Text(
                  'Лисёнок спит на лежанке. Погладь, чтобы разбудить.',
                  style: mutedText,
                )
              else if (!_knowsStroke && !home.care.mine && !_readingHistory)
                const Text('Проведи по лисёнку', style: mutedText),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: PetPlayerLine(
                      state.players?.me,
                      service: widget.service,
                      fallback: 'Ты',
                      complete: home.care.mine,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PetPlayerLine(
                      state.players?.partner,
                      service: widget.service,
                      fallback: 'Партнёр',
                      complete: home.care.partner,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 5,
                children: [
                  if (home.care.mine)
                    const StatusLabel('Поглажено сегодня', positive: true),
                  if (home.care.completed)
                    const StatusLabel('День заботы', positive: true),
                ],
              ),
              if (canAct && demoMove != null && !home.care.partner)
                OutlinedButton(
                  onPressed: () => _act(() => demoMove(state)),
                  child: const Text('Забота партнёра в демо'),
                ),
            ],
            if (_wokeUp || _ballReturned)
              Semantics(
                liveRegion: true,
                child: Text(
                  _wokeUp ? 'Лисёнок проснулся' : 'Лисёнок принёс мячик',
                  style: mutedText,
                ),
              ),
            if (lamp && _evening)
              Semantics(
                container: true,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('Последняя сказка'),
                  subtitle: Text(
                    lastStory?.title ?? 'Здесь появится готовая сказка',
                  ),
                  onTap: lastStory == null
                      ? null
                      : () => _openGame(
                          state,
                          PetGame.story,
                          roundId: lastStory.id,
                        ),
                ),
              ),
          ],
        ),
        if (home?.growthEvent case final PetGrowthEvent event
            when !_readingHistory && _viewedGrowth != _growthKey(event)) ...[
          const SizedBox(height: 10),
          _growthCard(state, event),
        ],
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() => _shopOpen = !_shopOpen),
              icon: const Icon(Icons.storefront_outlined),
              label: Text(_shopOpen ? 'Свернуть магазин' : 'Магазин'),
            ),
            if (home != null)
              OutlinedButton.icon(
                onPressed: () => _openMemories(state, shelf: false),
                icon: const Icon(Icons.book_outlined),
                label: const Text('Альбом'),
              ),
          ],
        ),
        if (_shopOpen) ...[
          const SizedBox(height: 8),
          _Shop(
            items: pet.shop,
            open: (item) => _shopDetails(pair, pet.id, item),
          ),
        ],
        if (home != null) ...[
          const SizedBox(height: 16),
          Text('Занятия вдвоём', style: titleStyle(23)),
          const SizedBox(height: 8),
          ..._activities(state, home),
        ],
        if (legacy != null)
          _CareCard(
            care: legacy,
            reaction: _reaction,
            act: canAct
                ? (action) => _act(
                    () => widget.service.careForPet(
                      pair,
                      pet.id,
                      action,
                      legacy.day,
                    ),
                  )
                : null,
            demoMove:
                canAct &&
                    demoMove != null &&
                    legacy.partnerActions.length < PetCareAction.values.length
                ? () => _act(() => demoMove(state))
                : null,
            showDemoMove: demoMove != null,
          ),
      ],
    ];
  }

  String _growthKey(PetGrowthEvent event) =>
      '${event.age.name}.${event.occurredAt.microsecondsSinceEpoch}';

  Widget _growthCard(PetState state, PetGrowthEvent event) {
    final adult = event.age == PetAge.adult;
    final game = adult ? PetGame.lighthouse : PetGame.walk;
    final offer = state.pet!.home!.offers
        .where((item) => item.game == game)
        .firstOrNull;
    void dismiss() {
      final key = _growthKey(event);
      setState(() => _viewedGrowth = key);
      unawaited(_remember('growth', key));
    }

    return PetCardPanel(
      color: Palette.paleSand,
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 56,
              child: PetPicture(adult ? 'map_fragment' : 'walk_map'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                adult ? 'Лисёнок стал взрослым' : 'Лисёнок подрос!',
                style: titleStyle(20),
              ),
            ),
            IconButton(
              tooltip: 'Закрыть событие взросления',
              onPressed: dismiss,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        Text(
          adult
              ? 'На старой карте проступила дорога к маяку.'
              : 'Лисёнок принёс карту для первой прогулки.',
          style: mutedText,
        ),
        if (offer?.available == true || offer?.roundId != null)
          OutlinedButton(
            onPressed: () {
              dismiss();
              _openGame(state, game, roundId: offer?.roundId);
            },
            child: Text(adult ? 'К маяку' : 'На прогулку'),
          ),
      ],
    );
  }

  Widget _quiz(PetState state, PetHome home) {
    final offer = home.offers
        .where((offer) => offer.game == PetGame.quiz)
        .firstOrNull;
    final rounds = home.rounds.where((round) => round.game == PetGame.quiz);
    final open = rounds
        .where((round) => round.status == PetRoundStatus.open)
        .firstOrNull;
    final latest = rounds
        .where((round) => round.status == PetRoundStatus.ready)
        .firstOrNull;
    final round =
        open ??
        (latest != null && latest.id > (_viewedQuiz ?? 0) ? latest : null) ??
        rounds.where((round) => round.id == offer?.roundId).firstOrNull ??
        (offer?.available == true ? null : latest);
    final mode = round?.mode ?? offer?.mode;
    final title = round?.title ?? offer?.title;
    final resultReady = round?.status == PetRoundStatus.ready;
    final mySecondTurn = round?.canPlay == true && round?.turn == 2;
    final status = switch (round) {
      PetRound(status: PetRoundStatus.ready) => 'Результат готов',
      PetRound(canPlay: false) => 'Ждём партнёра',
      PetRound(turn: 2) => 'Твой ход',
      _ when offer == null && round == null => 'Скоро новый квиз',
      _ => 'Начать квиз',
    };
    return Surface(
      key: const ValueKey('pet-daily-quiz'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      color: resultReady ? Palette.greenLight : Palette.paleRose,
      onTap: round != null || offer?.available == true
          ? () => _openGame(state, PetGame.quiz, roundId: round?.id)
          : null,
      child: Row(
        children: [
          const TileIcon(Icons.quiz_outlined),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Квиз дня', style: mutedText),
                if (title != null) Text(title, style: titleStyle(19)),
                if (mode != null && mode.title != title)
                  Text(mode.title, style: mutedText),
                Text(
                  status,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: resultReady ? Palette.green : Palette.plum,
                  ),
                ),
                if (state.players?.partner case final Profile partner
                    when mySecondTurn)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: PetPlayerLine(
                      partner,
                      service: widget.service,
                      detail: 'Ход принят',
                      size: 24,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Palette.plum),
        ],
      ),
    );
  }

  List<Widget> _activities(PetState state, PetHome home) {
    final games = [
      PetGame.dinner,
      PetGame.story,
      PetGame.walk,
      PetGame.lighthouse,
      if (state.pet?.mission?.game == PetGame.lullaby) PetGame.lullaby,
    ];
    return [for (final game in games) ..._activity(state, home, game)];
  }

  List<Widget> _activity(PetState state, PetHome home, PetGame game) {
    final offer = home.offers.where((offer) => offer.game == game).firstOrNull;
    final rounds = home.rounds.where((round) => round.game == game);
    final continued = rounds.where(
      (round) =>
          round.id != offer?.roundId && round.status != PetRoundStatus.ready,
    );
    final linked = rounds
        .where((round) => round.id == offer?.roundId)
        .firstOrNull;
    final last = offer == null && continued.isEmpty ? rounds.firstOrNull : null;
    final mission = state.pet?.mission;
    final lastStory = home.lastStory;
    Widget roundLink(PetRound round) => _GameLink(
      game: game,
      subtitle: [
        lastStory != null && lastStory.id == round.id
            ? lastStory.title
            : round.title,
        petRoundStatus(round),
      ].where((text) => text != game.title).join(' · '),
      actor: round.canPlay && round.turn != null && round.turn! > 1
          ? state.players?.partner
          : null,
      service: widget.service,
      onTap: () => _openGame(state, game, roundId: round.id),
    );
    return [
      for (final round in continued) roundLink(round),
      if (game.isMission && mission?.game == game)
        _GameLink(
          game: game,
          subtitle: switch (mission!) {
            PetMission(completed: true) =>
              game == PetGame.dinner ? 'Ужин готов' : 'Готово',
            PetMission(canPlay: false) => 'Ждём партнёра',
            PetMission(turn: 2) =>
              game == PetGame.dinner ? 'Твой ход · Приготовь ужин' : 'Твой ход',
            _ => game == PetGame.dinner ? 'Собери тарелку' : 'Можно начать',
          },
          actor: mission.canPlay && mission.turn == 2
              ? state.players?.partner
              : null,
          service: widget.service,
          onTap: () => _openGame(state, game),
        )
      else if (linked ?? last case final PetRound round)
        roundLink(round)
      else if (offer?.available == true)
        _GameLink(
          game: game,
          subtitle: offer!.title == game.title ? 'Можно начать' : offer.title,
          service: widget.service,
          onTap: () => _openGame(state, game),
        )
      else if (continued.isEmpty)
        _GameLink(
          game: game,
          subtitle: game.isJourney ? 'Откроется позже' : 'В другой день',
          service: widget.service,
        ),
    ];
  }
}

class _GameLink extends StatelessWidget {
  const _GameLink({
    required this.game,
    required this.subtitle,
    required this.service,
    this.actor,
    this.onTap,
  });

  final PetGame game;
  final String subtitle;
  final FmlService service;
  final Profile? actor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Surface(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: onTap,
      child: Row(
        children: [
          TileIcon(switch (game) {
            PetGame.dinner => Icons.restaurant_outlined,
            PetGame.story => Icons.menu_book_outlined,
            PetGame.walk => Icons.park_outlined,
            PetGame.lighthouse => Icons.explore_outlined,
            PetGame.lullaby => Icons.music_note_outlined,
            PetGame.quiz => Icons.quiz_outlined,
          }),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(game.title, style: titleStyle(18)),
                Text(subtitle, style: mutedText),
                if (actor != null)
                  PetPlayerLine(
                    actor,
                    service: service,
                    detail: 'Ход принят',
                    size: 24,
                  ),
              ],
            ),
          ),
          Icon(
            onTap == null ? Icons.lock_outline : Icons.chevron_right_rounded,
            color: Palette.plum,
            size: 19,
          ),
        ],
      ),
    ),
  );
}

class _WarmthCard extends StatelessWidget {
  const _WarmthCard({
    required this.egg,
    required this.hatched,
    required this.playing,
    required this.warm,
    required this.watch,
    required this.demoWarm,
    required this.demoEnabled,
  });

  final PetEgg egg;
  final bool hatched;
  final bool playing;
  final VoidCallback? warm;
  final VoidCallback? watch;
  final VoidCallback? demoWarm;
  final bool demoEnabled;

  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                hatched ? 'Яйцо согрето' : 'Согрейте яйцо',
                style: titleStyle(23),
              ),
            ),
            const SizedBox(width: 10),
            StatusLabel(
              '${egg.progress}/${egg.requiredContributions}',
              positive: hatched,
            ),
          ],
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: egg.progress / egg.requiredContributions,
          borderRadius: BorderRadius.circular(6),
          backgroundColor: Palette.rose,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            StatusLabel(
              egg.warmedByMe ? 'Вы согрели' : 'Ваш согрев впереди',
              positive: egg.warmedByMe,
            ),
            StatusLabel(
              egg.warmedByPartner ? 'Партнёр согрел' : 'Ждём партнёра',
              positive: egg.warmedByPartner,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (hatched)
          FilledButton.icon(
            onPressed: watch,
            icon: const Icon(Icons.auto_awesome_rounded),
            label: Text(playing ? 'Вылупляется…' : 'Посмотреть вылупление'),
          )
        else if (!egg.warmedByMe)
          FilledButton.icon(
            onPressed: warm,
            icon: const Icon(Icons.favorite_outline_rounded),
            label: const Text('Согреть'),
          ),
        if (demoWarm != null)
          OutlinedButton(
            onPressed: demoEnabled ? demoWarm : null,
            child: const Text('Согреть за партнёра'),
          ),
      ],
    ),
  );
}

class _CareCard extends StatelessWidget {
  const _CareCard({
    required this.care,
    required this.reaction,
    required this.act,
    required this.demoMove,
    required this.showDemoMove,
  });

  final PetCare care;
  final PetCareResult? reaction;
  final void Function(PetCareAction)? act;
  final VoidCallback? demoMove;
  final bool showDemoMove;

  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Уход сегодня', style: titleStyle(23))),
            const SizedBox(width: 8),
            StatusLabel('${care.starsEarned}/${care.dailyMax} ★'),
          ],
        ),
        const SizedBox(height: 5),
        Text('Действия обновляются в 00:00 по Москве', style: mutedText),
        const SizedBox(height: 10),
        for (final action in [PetCareAction.feed, PetCareAction.play])
          _CareRow(
            action: action,
            care: care,
            act: act,
            reacting: reaction?.action == action,
          ),
        const Divider(height: 20),
        Text(
          care.bonusAwarded
              ? 'Бонус пары +${care.bonusReward} ★ получен'
              : 'По одному действию от каждого — бонус +${care.bonusReward} ★',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: care.bonusAwarded ? Palette.green : Palette.berry,
          ),
        ),
        if (showDemoMove)
          OutlinedButton(
            onPressed: demoMove,
            child: const Text('Ход партнёра'),
          ),
      ],
    ),
  );
}

class _CareRow extends StatelessWidget {
  const _CareRow({
    required this.action,
    required this.care,
    required this.act,
    required this.reacting,
  });

  final PetCareAction action;
  final PetCare care;
  final void Function(PetCareAction)? act;
  final bool reacting;

  @override
  Widget build(BuildContext context) {
    final done = care.myActions.contains(action);
    return InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: act == null || done ? null : () => act!(action),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(petCareIcon(action), size: 21, color: Palette.plum),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (care.partnerActions.contains(action))
                      Text(
                        'Партнёр ✓',
                        style: mutedText.copyWith(fontSize: 12),
                      ),
                    if (reacting)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          action.reaction,
                          style: mutedText.copyWith(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
              if (done)
                const StatusLabel('Готово', positive: true)
              else
                StatusLabel('+${care.actionReward} ★'),
            ],
          ),
        ),
      ),
    );
  }
}

class _Shop extends StatelessWidget {
  const _Shop({required this.items, required this.open});

  final List<PetShopItem> items;
  final ValueChanged<PetShopItem> open;

  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      children: [
        for (final (index, item) in items.indexed) ...[
          if (index > 0) const Divider(height: 20),
          ListTile(
            key: ValueKey('pet-shop-${item.kind.code}'),
            contentPadding: EdgeInsets.zero,
            leading: SizedBox.square(
              dimension: 44,
              child: PetPicture(item.kind.code),
            ),
            title: Text(item.kind.title),
            subtitle: Text(
              item.purchased ? '${item.price} ★ · Куплено' : '${item.price} ★',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => open(item),
          ),
        ],
      ],
    ),
  );
}
