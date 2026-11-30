import 'package:flutter/material.dart';

import 'fml_service.dart';
import 'models.dart';
import 'pet_dinner_art.dart';
import 'pet_models.dart';
import 'pet_visual.dart';
import 'ui.dart';

class PetCardPanel extends StatelessWidget {
  const PetCardPanel({
    super.key,
    required this.children,
    this.color = Palette.white,
  });

  final List<Widget> children;
  final Color color;

  @override
  Widget build(BuildContext context) => Surface(
    color: color,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: children,
    ),
  );
}

class PetPlayerLine extends StatelessWidget {
  const PetPlayerLine(
    this.player, {
    super.key,
    required this.service,
    this.fallback = 'Партнёр',
    this.detail,
    this.complete,
    this.size = 28,
  });

  final Profile? player;
  final FmlService service;
  final String fallback;
  final String? detail;
  final bool? complete;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: detail == null
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    children: [
      if (player case final Profile profile) ...[
        AccountAvatar(profile, service: service, size: size),
        const SizedBox(width: 5),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              player?.username ?? fallback,
              style: mutedText.copyWith(fontWeight: FontWeight.w600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (detail != null) Text(detail!),
          ],
        ),
      ),
      if (complete case final bool done)
        Icon(
          done ? Icons.check_circle_outline : Icons.circle_outlined,
          color: done ? Palette.green : Palette.muted,
          size: 16,
          semanticLabel: done ? 'Готово' : 'Ожидается',
        ),
    ],
  );
}

class PetStoryText extends StatelessWidget {
  const PetStoryText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => SelectableText(
    text,
    style: titleStyle(
      18,
    ).copyWith(fontWeight: FontWeight.w400, height: 1.6, letterSpacing: 0),
  );
}

class PetOptions extends StatelessWidget {
  const PetOptions(
    this.options, {
    super.key,
    required this.selected,
    this.onChoose,
  });

  final List<PetOption> options;
  final Set<String> selected;
  final ValueChanged<String>? onChoose;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 5,
    children: [
      for (final option in options)
        Semantics(
          selected: selected.contains(option.id),
          child: OutlinedButton(
            onPressed: onChoose == null ? null : () => onChoose!(option.id),
            style: OutlinedButton.styleFrom(
              alignment: AlignmentDirectional.centerStart,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              backgroundColor: selected.contains(option.id)
                  ? Palette.rose
                  : null,
            ),
            child: Text(option.label),
          ),
        ),
    ],
  );
}

class PetStoryTurn extends StatefulWidget {
  const PetStoryTurn({
    super.key,
    required this.cards,
    required this.busy,
    required this.send,
  });

  final List<PetCard> cards;
  final bool busy;
  final ValueChanged<List<PetAnswer>> send;

  @override
  State<PetStoryTurn> createState() => _PetStoryTurnState();
}

class _PetStoryTurnState extends State<PetStoryTurn>
    with AutomaticKeepAliveClientMixin {
  final _fields = <String, TextEditingController>{};

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  String _text(PetCard card) => _fields[card.id]?.text.trim() ?? '';

  void _send() {
    FocusScope.of(context).unfocus();
    widget.send([for (final card in widget.cards) _answer(card)]);
  }

  PetAnswer _answer(PetCard card) {
    final value = _text(card);
    final option = card.options
        .where((option) => option.label == value)
        .firstOrNull;
    return option == null
        ? PetAnswer(card.id, text: value)
        : PetAnswer(card.id, optionId: option.id);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final valid =
        widget.cards.isNotEmpty &&
        widget.cards.every((card) {
          final value = _text(card);
          return value.isNotEmpty && value.runes.length <= 160;
        });
    return PetCardPanel(
      children: [
        for (final (index, card) in widget.cards.indexed) ...[
          Text(card.text, style: titleStyle(19)),
          TextField(
            key: ValueKey('pet-story-${card.id}'),
            controller: _fields.putIfAbsent(card.id, TextEditingController.new),
            enabled: !widget.busy,
            maxLength: 160,
            decoration: InputDecoration(labelText: 'Деталь ${index + 1}'),
            onChanged: (_) => setState(() {}),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final option in card.options)
                ActionChip(
                  label: Text(option.label),
                  onPressed: widget.busy
                      ? null
                      : () => setState(
                          () => _fields[card.id]!.text = option.label,
                        ),
                ),
            ],
          ),
          if (index + 1 < widget.cards.length) const Divider(),
        ],
        FilledButton(
          onPressed: widget.busy || !valid ? null : _send,
          child: const Text('Передать свои детали'),
        ),
      ],
    );
  }
}

class PetQuizTurn extends StatefulWidget {
  const PetQuizTurn({
    super.key,
    required this.round,
    required this.busy,
    required this.send,
  });

  final PetRound round;
  final bool busy;
  final ValueChanged<List<PetAnswer>> send;

  @override
  State<PetQuizTurn> createState() => _PetQuizTurnState();
}

class _PetQuizTurnState extends State<PetQuizTurn>
    with AutomaticKeepAliveClientMixin {
  final _answers = <String, PetAnswer>{};
  int _index = 0;
  String? _choice;
  String? _guess;

  @override
  bool get wantKeepAlive => true;

  void _go(int index) {
    setState(() {
      _index = index;
      final cards = widget.round.cards;
      final answer = index >= cards.length ? null : _answers[cards[index].id];
      _choice = answer?.optionId;
      _guess = answer?.guessId;
    });
  }

  void _next(PetAnswer answer) {
    _answers[answer.cardId] = answer;
    _go(_index + 1);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cards = widget.round.cards;
    if (cards.isEmpty) return const Text('Вопросы пока недоступны.');
    if (_index >= cards.length) {
      final answers = [
        for (final card in cards)
          if (_answers[card.id] case final PetAnswer answer) answer,
      ];
      return PetCardPanel(
        children: [
          Text('Твой блок готов', style: titleStyle(22)),
          Text(
            'Отвечено ${answers.where((answer) => !answer.skipped).length} из ${cards.length}. Пропуски относятся только к твоей части.',
          ),
          FilledButton(
            onPressed: widget.busy || answers.length != cards.length
                ? null
                : () => widget.send(answers),
            child: const Text('Отправить ответы'),
          ),
          TextButton(
            onPressed: widget.busy ? null : () => _go(cards.length - 1),
            child: const Text('Вернуться к вопросам'),
          ),
        ],
      );
    }
    final card = cards[_index];
    final guess = widget.round.mode == PetQuizMode.guessChoice;
    final canChoose = !widget.busy;
    return PetCardPanel(
      children: [
        Text('Вопрос ${_index + 1} из ${cards.length}', style: mutedText),
        Text(card.text, style: titleStyle(23)),
        if (guess) const Text('Твой выбор'),
        PetOptions(
          card.options,
          selected: {?_choice},
          onChoose: canChoose ? (id) => setState(() => _choice = id) : null,
        ),
        if (guess) ...[
          const Text('Что выберет партнёр?'),
          PetOptions(
            card.options,
            selected: {?_guess},
            onChoose: canChoose ? (id) => setState(() => _guess = id) : null,
          ),
        ],
        FilledButton(
          onPressed: canChoose && _choice != null && (!guess || _guess != null)
              ? () => _next(
                  PetAnswer(card.id, optionId: _choice, guessId: _guess),
                )
              : null,
          child: Text(
            _index + 1 == cards.length ? 'Проверить блок' : 'Следующий вопрос',
          ),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            if (_index > 0)
              TextButton(
                onPressed: canChoose ? () => _go(_index - 1) : null,
                child: const Text('Предыдущий'),
              ),
            TextButton(
              onPressed: canChoose
                  ? () => _next(PetAnswer(card.id, skipped: true))
                  : null,
              child: const Text('Пропустить'),
            ),
          ],
        ),
      ],
    );
  }
}

class PetJourneyTurn extends StatefulWidget {
  const PetJourneyTurn({
    super.key,
    required this.card,
    required this.busy,
    required this.send,
  });

  final PetCard card;
  final bool busy;
  final ValueChanged<List<PetAnswer>> send;

  @override
  State<PetJourneyTurn> createState() => _PetJourneyTurnState();
}

class _PetJourneyTurnState extends State<PetJourneyTurn> {
  String? _choice;

  @override
  Widget build(BuildContext context) => PetCardPanel(
    children: [
      Text(widget.card.text, style: titleStyle(22)),
      PetOptions(
        widget.card.options,
        selected: {?_choice},
        onChoose: widget.busy ? null : (id) => setState(() => _choice = id),
      ),
      FilledButton(
        onPressed: widget.busy || _choice == null
            ? null
            : () => widget.send([PetAnswer(widget.card.id, optionId: _choice)]),
        child: const Text('Подтвердить выбор'),
      ),
    ],
  );
}

class PetDinnerPlate extends StatelessWidget {
  const PetDinnerPlate(
    this.mission, {
    super.key,
    required this.service,
    this.players,
  });

  final PetMission mission;
  final FmlService service;
  final ({Profile me, Profile partner})? players;

  @override
  Widget build(BuildContext context) {
    final dinner = mission.dinner!;
    if (dinner.compose case final PetDinnerCompose compose) {
      return _composedPlate(compose);
    }
    final first = mission.moves.firstOrNull?.answer;
    final have = (first?['base_ingredient_ids'] as List? ?? const [])
        .cast<String>();
    final topping = mission.moves.length >= 2
        ? mission.moves[1].answer['topping_ingredient_id']
        : null;
    final recipe = dinner.recipes
        .where((recipe) => recipe.id == first?['recipe_id'])
        .firstOrNull;
    return PetCardPanel(
      color: Palette.paleSand,
      children: [
        if (mission.completed || first == null)
          Center(
            child: SizedBox.square(
              dimension: 116,
              child: mission.completed
                  ? PetDinnerServing(
                      variant: mission.variantId,
                      result: first?['recipe_id'] as String?,
                    )
                  : const PetPicture('dinner_plate'),
            ),
          ),
        Text(recipe?.title ?? 'Соберём тарелку', style: titleStyle(21)),
        if (first != null) ...[
          _plateAuthor(mission.moves.first.byMe),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final ingredient in [...dinner.base, ...dinner.toppings])
                if (have.contains(ingredient.id) || topping == ingredient.id)
                  StatusLabel(ingredient.label, positive: true),
            ],
          ),
        ],
      ],
    );
  }

  Widget _composedPlate(PetDinnerCompose compose) {
    final plate = compose.plate;
    final dish = compose.result;
    final first = mission.moves.firstOrNull;
    final second = mission.moves.length == 2 ? mission.moves[1].answer : null;
    return PetCardPanel(
      color: Palette.paleSand,
      children: [
        if (dish == null && plate != null)
          Text(
            mission.moves.firstOrNull?.byMe == true
                ? 'Тарелка у партнёра'
                : 'Тарелка партнёра',
            style: titleStyle(21),
          ),
        if (compose.wish case final String wish)
          Text('«$wish»', style: mutedText),
        if (mission.completed || dish != null || plate == null)
          Center(
            child: SizedBox.square(
              dimension: 116,
              child: mission.completed || dish != null
                  ? PetDinnerServing(
                      variant: mission.variantId,
                      result: dish?.id,
                      base: plate?.base.id,
                    )
                  : const PetPicture('dinner_plate'),
            ),
          ),
        if (plate != null) ...[
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              StatusLabel(plate.base.label, positive: true),
              for (final ingredient in plate.ingredients)
                StatusLabel(ingredient.label, positive: true),
              for (final addition in compose.additions)
                if (addition.id == second?['addition_id'])
                  StatusLabel(addition.label, positive: true),
            ],
          ),
          if (dish == null && first != null) _plateAuthor(first.byMe),
        ],
        if (dish != null) ...[
          const StatusLabel('Ужин готов', positive: true),
          Text(dish.title, style: titleStyle(26)),
          Text(dish.presentation),
          Text(dish.reaction, style: mutedText),
          if (dish.wishMet == true)
            const StatusLabel('Пожелание исполнено', positive: true),
        ],
      ],
    );
  }

  Widget _plateAuthor(bool byMe) => PetPlayerLine(
    byMe ? players?.me : players?.partner,
    service: service,
    fallback: byMe ? 'Ты' : 'Партнёр',
    detail: byMe ? 'Основу собрали вы' : 'Основу собрал партнёр',
  );
}

class PetMissionTurn extends StatefulWidget {
  const PetMissionTurn({
    super.key,
    required this.mission,
    required this.busy,
    required this.send,
  });

  final PetMission mission;
  final bool busy;
  final ValueChanged<Json> send;

  @override
  State<PetMissionTurn> createState() => _PetMissionTurnState();
}

class _PetMissionTurnState extends State<PetMissionTurn>
    with AutomaticKeepAliveClientMixin {
  String? _recipeId;
  String? _baseId;
  String? _methodId;
  String? _additionId;
  final _base = <String>{};
  String? _topping;
  final _notes = <String>[];

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dinner = widget.mission.dinner;
    if (dinner?.compose case final PetDinnerCompose compose) {
      return widget.mission.turn == 1
          ? _composePlate(compose)
          : _finishPlate(compose);
    }
    return dinner != null ? _dinner(dinner) : _lullaby();
  }

  Widget _composePlate(PetDinnerCompose compose) {
    final plates = compose.plateOptions
        .where(
          (plate) =>
              plate.baseId == _baseId &&
              _base.every(plate.ingredientIds.contains),
        )
        .toList();
    return PetCardPanel(
      children: [
        Text('Собери тарелку', style: titleStyle(24)),
        if (compose.wish case final String wish)
          Text('«$wish»', style: mutedText),
        if (_baseId == null)
          const Center(
            child: SizedBox.square(
              dimension: 100,
              child: PetPicture('dinner_plate'),
            ),
          ),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            StatusLabel(
              compose.bases
                      .where((base) => base.id == _baseId)
                      .firstOrNull
                      ?.label ??
                  'Основа',
              positive: _baseId != null,
            ),
            for (final ingredient in compose.ingredients)
              if (_base.contains(ingredient.id))
                StatusLabel(ingredient.label, positive: true),
            for (var i = _base.length; i < 2; i++)
              const StatusLabel('Ингредиент'),
          ],
        ),
        const Text('Выбери основу'),
        PetOptions(
          compose.bases,
          selected: {?_baseId},
          onChoose: widget.busy
              ? null
              : (id) => setState(() {
                  _baseId = id;
                  _base.clear();
                }),
        ),
        if (_baseId != null) ...[
          const Text('Добавь два ингредиента'),
          PetOptions(
            compose.ingredients
                .where(
                  (ingredient) => plates.any(
                    (plate) => plate.ingredientIds.contains(ingredient.id),
                  ),
                )
                .toList(),
            selected: _base,
            onChoose: widget.busy
                ? null
                : (id) => setState(() {
                    if (!_base.remove(id) && _base.length < 2) _base.add(id);
                  }),
          ),
        ],
        FilledButton(
          onPressed: widget.busy || _base.length != 2 || plates.isEmpty
              ? null
              : () => widget.send({
                  'base_id': _baseId,
                  'base_ingredient_ids': _base.toList(),
                }),
          child: const Text('Передать тарелку'),
        ),
      ],
    );
  }

  Widget _finishPlate(PetDinnerCompose compose) {
    final additions = {
      for (final finish in compose.finishes)
        if (finish.methodId == _methodId) finish.additionId,
    };
    return PetCardPanel(
      children: [
        Text('Приготовь ужин', style: titleStyle(24)),
        const Text('Как приготовить?'),
        PetOptions(
          compose.methods,
          selected: {?_methodId},
          onChoose: widget.busy
              ? null
              : (id) => setState(() {
                  _methodId = id;
                  _additionId = null;
                }),
        ),
        if (additions.isNotEmpty) ...[
          const Text('Выбери добавку'),
          PetOptions(
            compose.additions
                .where((card) => additions.contains(card.id))
                .toList(),
            selected: {?_additionId},
            onChoose: widget.busy
                ? null
                : (id) => setState(() => _additionId = id),
          ),
        ],
        FilledButton(
          onPressed: widget.busy || !additions.contains(_additionId)
              ? null
              : () => widget.send({
                  'method_id': _methodId,
                  'addition_id': _additionId,
                }),
          child: const Text('Подать ужин'),
        ),
      ],
    );
  }

  Widget _dinner(PetDinner dinner) {
    final first = widget.mission.turn == 1;
    final recipe = dinner.recipes
        .where((item) => item.id == _recipeId)
        .firstOrNull;
    return PetCardPanel(
      children: [
        if (first) ...[
          Text('Выбери рецепт', style: titleStyle(21)),
          PetOptions(
            [
              for (final recipe in dinner.recipes)
                PetOption.fromJson({'id': recipe.id, 'label': recipe.title}),
            ],
            selected: {?_recipeId},
            onChoose: widget.busy
                ? null
                : (id) => setState(() {
                    _recipeId = id;
                    _base.clear();
                  }),
          ),
          if (recipe != null) ...[
            Text(recipe.hint, style: mutedText),
            PetOptions(
              dinner.base,
              selected: _base,
              onChoose: widget.busy
                  ? null
                  : (id) => setState(() {
                      if (!_base.remove(id) && _base.length < 2) _base.add(id);
                    }),
            ),
          ],
        ] else ...[
          Text('Выбери добавку', style: titleStyle(21)),
          if (dinner.toppingHint case final String hint)
            Text(hint, style: mutedText),
          PetOptions(
            dinner.toppings,
            selected: {?_topping},
            onChoose: widget.busy
                ? null
                : (id) => setState(() => _topping = id),
          ),
        ],
        FilledButton(
          onPressed:
              widget.busy ||
                  (first
                      ? recipe == null || _base.length != 2
                      : _topping == null)
              ? null
              : () => widget.send(
                  first
                      ? {
                          'recipe_id': recipe!.id,
                          'base_ingredient_ids': _base.toList(),
                        }
                      : {'topping_ingredient_id': _topping},
                ),
          child: Text(first ? 'Передать тарелку' : 'Подать ужин'),
        ),
      ],
    );
  }

  Widget _lullaby() {
    final lullaby = widget.mission.lullaby;
    if (lullaby == null) return const Text('Карточки задания пока недоступны.');
    final first = widget.mission.moves.firstOrNull?.answer['notes'] as List?;
    String label(Object? id) =>
        lullaby.bells.where((note) => note.id == id).firstOrNull?.label ?? '';
    return PetCardPanel(
      children: [
        if (first != null)
          Text('Мелодия партнёра — ${first.map(label).join(' · ')}'),
        Text(
          _notes.isEmpty
              ? 'Выбери ${lullaby.length} ноты'
              : _notes.map(label).join(' · '),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final note in lullaby.bells)
              ActionChip(
                label: Text(note.label),
                onPressed: widget.busy || _notes.length == lullaby.length
                    ? null
                    : () => setState(() => _notes.add(note.id)),
              ),
          ],
        ),
        TextButton(
          onPressed: widget.busy || _notes.isEmpty
              ? null
              : () => setState(_notes.clear),
          child: const Text('Начать заново'),
        ),
        FilledButton(
          onPressed:
              widget.busy ||
                  _notes.length != lullaby.length ||
                  _notes.toSet().length < lullaby.distinct
              ? null
              : () => widget.send({'notes': List.of(_notes)}),
          child: const Text('Отправить мелодию'),
        ),
      ],
    );
  }
}
