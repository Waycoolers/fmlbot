import 'dart:math';

import 'package:flutter/material.dart';

import 'fml_service.dart';
import 'models.dart';
import 'ui.dart';

class PlansPage extends StatelessWidget {
  const PlansPage({
    super.key,
    required this.service,
    required this.openProfile,
  });

  final FmlService service;
  final VoidCallback openProfile;

  @override
  Widget build(BuildContext context) => DataPage(
    load: () => (service.me(), service.plans()).wait,
    buildContent: (context, data, reload) {
      final (profile, items) = data;
      return [
        const PageTitle('Планы на двоих'),
        if (!profile.isPaired)
          EmptyState(
            Icons.people_outline,
            'Пригласите партнёра',
            'После подключения пары можно предлагать идеи и договариваться о времени.',
            action: FilledButton(
              onPressed: openProfile,
              child: const Text('Подключить пару'),
            ),
          )
        else ...[
          Surface(
            color: Palette.sand,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TileIcon(
                  Icons.auto_awesome_outlined,
                  color: Palette.white,
                ),
                const SizedBox(height: 12),
                Text('Чем займёмся вместе?', style: titleStyle(26)),
                const SizedBox(height: 6),
                const Text(
                  'Опишите, чего хочется, и выберите одну из двух идей.',
                  style: mutedText,
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () async {
                    final sent = await openEditor(
                      context,
                      _PlanMaker(service: service, profile: profile),
                    );
                    if (sent && context.mounted) {
                      notify(context, 'План предложен партнёру.');
                      await reload();
                    }
                  },
                  child: const Text('Подобрать идеи'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Предстоящие планы', style: titleStyle(24)),
          const SizedBox(height: 11),
          if (items.isEmpty)
            const Text(
              'Когда вы предложите план, он появится здесь.',
              style: mutedText,
            ),
          for (final plan in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Surface(
                onTap: () async {
                  await openEditor(
                    context,
                    _PlanDetails(
                      service: service,
                      profile: profile,
                      id: plan.id,
                    ),
                  );
                  await reload();
                },
                child: Row(
                  children: [
                    CalendarTile(
                      plan.startsAt,
                      highlighted: plan.awaits(profile.id),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plan.card.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            timeLabel(context, plan.startsAt),
                            style: mutedText,
                          ),
                          const SizedBox(height: 7),
                          StatusLabel(
                            plan.awaits(profile.id)
                                ? 'Ответьте на приглашение'
                                : plan.status.label,
                            positive: plan.status == PlanStatus.confirmed,
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Palette.muted,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ];
    },
  );
}

class _PlanMaker extends StatefulWidget {
  const _PlanMaker({required this.service, required this.profile});

  final FmlService service;
  final Profile profile;

  @override
  State<_PlanMaker> createState() => _PlanMakerState();
}

class _PlanMakerState extends State<_PlanMaker> {
  final _form = GlobalKey<FormState>();
  final _brief = TextEditingController();
  List<PlanCard>? _options;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _brief.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final options = await widget.service.planOptions(
        widget.profile,
        _brief.text.trim(),
      );
      if (mounted) setState(() => _options = options);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choose(PlanCard card) async {
    final sent = await proposePlanCard(
      context,
      widget.service,
      widget.profile,
      card,
    );
    if (sent && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    return Scaffold(
      appBar: AppBar(
        title: Text(options == null ? 'Подобрать идеи' : 'Выбрать идею'),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (options == null)
                  Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _brief,
                          enabled: !_busy,
                          minLines: 4,
                          maxLines: 7,
                          maxLength: 600,
                          decoration: const InputDecoration(
                            labelText: 'Чего вам хочется?',
                            hintText:
                                'Вечером дома, два свободных часа, бюджет до 1000 ₽',
                            alignLabelWithHint: true,
                          ),
                          validator: requiredText,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          ErrorText(_error!),
                        ],
                        const SizedBox(height: 14),
                        if (_busy) const LinearProgressIndicator(),
                        const SizedBox(height: 7),
                        FilledButton(
                          onPressed: _busy ? null : _generate,
                          child: Text(
                            _busy ? 'Подбираем идеи…' : 'Показать варианты',
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  for (final card in options)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Surface(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _PlanCardBody(card),
                            const SizedBox(height: 17),
                            FilledButton(
                              onPressed: () => _choose(card),
                              child: const Text('Выбрать время'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  OutlinedButton(
                    onPressed: () => setState(() => _options = null),
                    child: const Text('Изменить запрос'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool> proposePlanCard(
  BuildContext context,
  FmlService service,
  Profile profile,
  PlanCard card, {
  String? draftId,
}) {
  final random = Random.secure();
  final id =
      draftId ??
      List.generate(
        8,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
  return openEditor(
    context,
    _PlanTimeEditor(
      title: 'Предложить план',
      subtitle: card.title,
      action: 'Отправить предложение',
      save: (start) => service.proposePlan(profile, card, start, id),
    ),
  );
}

class _PlanDetails extends StatefulWidget {
  const _PlanDetails({
    required this.service,
    required this.profile,
    required this.id,
  });

  final FmlService service;
  final Profile profile;
  final int id;

  @override
  State<_PlanDetails> createState() => _PlanDetailsState();
}

class _PlanDetailsState extends State<_PlanDetails> {
  bool _busy = false;

  Future<void> _apply(
    CouplePlan plan,
    PlanAction action,
    Future<void> Function() reload,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (action == PlanAction.reschedule) {
        final saved = await openEditor(
          context,
          _PlanTimeEditor(
            title: 'Предложить другое время',
            subtitle: plan.card.title,
            initial: plan.startsAt,
            action: 'Предложить время',
            save: (start) =>
                widget.service.changePlan(plan, action, startsAt: start),
          ),
        );
        if (saved) await reload();
        return;
      }
      if (action == PlanAction.cancel) {
        final accepted = await confirm(
          context,
          'Отменить план?',
          'План исчезнет из списка предстоящих.',
          'Отменить план',
        );
        if (!accepted || !mounted) return;
      }
      await widget.service.changePlan(plan, action);
      await reload();
    } catch (error) {
      if (mounted) notify(context, errorMessage(error));
      if (error is AppError && error.status == 409) await reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Совместный план')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: DataPage<CouplePlan>(
            load: () => widget.service.plan(widget.id),
            buildContent: (context, plan, reload) => [
              Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusLabel(
                      plan.status.label,
                      positive: plan.status == PlanStatus.confirmed,
                    ),
                    const SizedBox(height: 12),
                    Text(_startLabel(context, plan.startsAt), style: mutedText),
                    const SizedBox(height: 12),
                    _PlanCardBody(plan.card),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (plan.awaits(widget.profile.id)) ...[
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _apply(plan, PlanAction.accept, reload),
                  child: const Text('Принять план'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _apply(plan, PlanAction.reschedule, reload),
                  child: const Text('Предложить другое время'),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _apply(plan, PlanAction.decline, reload),
                  child: const Text('Отклонить'),
                ),
              ] else if (plan.canCancel(widget.profile.id))
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _apply(plan, PlanAction.cancel, reload),
                  child: const Text('Отменить план'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PlanCardBody extends StatelessWidget {
  const _PlanCardBody(this.card);

  final PlanCard card;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(card.title, style: titleStyle(25)),
      const SizedBox(height: 7),
      Text('${card.duration} мин · ${card.cost}', style: mutedText),
      const SizedBox(height: 12),
      const Text('Подготовка', style: TextStyle(fontWeight: FontWeight.w700)),
      Text(card.preparation, style: mutedText),
      const SizedBox(height: 12),
      for (final (index, step) in card.steps.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${index + 1}.  ',
                style: const TextStyle(
                  color: Palette.plum,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Expanded(child: Text(step, style: const TextStyle(height: 1.35))),
            ],
          ),
        ),
      const SizedBox(height: 6),
      const Text(
        'Запасной вариант',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      Text(card.backup, style: mutedText),
    ],
  );
}

class _PlanTimeEditor extends StatefulWidget {
  const _PlanTimeEditor({
    required this.title,
    required this.subtitle,
    required this.action,
    required this.save,
    this.initial,
  });

  final String title;
  final String subtitle;
  final String action;
  final Future<void> Function(DateTime) save;
  final DateTime? initial;

  @override
  State<_PlanTimeEditor> createState() => _PlanTimeEditorState();
}

class _PlanTimeEditorState extends State<_PlanTimeEditor> {
  late DateTime? _start = widget.initial;

  Future<void> _pick() async {
    final now = DateTime.now();
    final last = DateTime(now.year + 1, now.month, now.day);
    final current = _start;
    final suggested =
        current != null &&
            current.isAfter(now) &&
            !DateUtils.dateOnly(current).isAfter(last)
        ? current
        : now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: suggested,
      firstDate: DateUtils.dateOnly(now),
      lastDate: last,
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(suggested),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (mounted && time != null) {
      setState(
        () => _start = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        ),
      );
    }
  }

  Future<void> _save() {
    final start = _start;
    final now = DateTime.now();
    final last = DateTime(
      now.year + 1,
      now.month,
      now.day,
      now.hour,
      now.minute,
    );
    if (start == null || !start.isAfter(now) || start.isAfter(last)) {
      throw const AppError('Выберите время в будущем, в пределах года.');
    }
    return widget.save(start);
  }

  @override
  Widget build(BuildContext context) {
    final start = _start;
    return FormPage(
      title: widget.title,
      action: widget.action,
      submit: _save,
      children: [
        Text(widget.subtitle, style: titleStyle(25)),
        const SizedBox(height: 15),
        OutlinedButton.icon(
          onPressed: _pick,
          icon: const Icon(Icons.schedule_rounded),
          label: Text(
            start == null
                ? 'Выбрать дату и время'
                : _startLabel(context, start),
          ),
        ),
      ],
    );
  }
}

String _startLabel(BuildContext context, DateTime start) =>
    '${dayLabel(start)} · ${timeLabel(context, start)}';
