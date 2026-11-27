import 'package:flutter/material.dart';

import 'fml_service.dart';
import 'models.dart';
import 'ui.dart';

class DatesPage extends StatelessWidget {
  const DatesPage({super.key, required this.service});

  final FmlService service;

  Future<void> _add(
    BuildContext context,
    Profile profile,
    Future<void> Function() reload,
  ) async {
    final saved = await openEditor(
      context,
      _DateEditor(service: service, profile: profile),
    );
    if (saved && context.mounted) {
      notify(context, 'Дата добавлена.');
      await reload();
    }
  }

  @override
  Widget build(BuildContext context) => DataPage(
    load: () => (service.me(), service.dates()).wait,
    buildContent: (context, data, reload) {
      final (profile, dates) = data;
      final items = upcomingDates(dates, DateTime.now());
      return [
        PageTitle(
          'Важные даты',
          action: IconButton.filledTonal(
            tooltip: 'Добавить дату',
            onPressed: () => _add(context, profile, reload),
            icon: const Icon(Icons.add_rounded),
          ),
        ),
        if (items.isEmpty)
          EmptyState(
            Icons.calendar_month_outlined,
            'Календарь пока пуст',
            'Добавьте событие, которое хотите отмечать каждый год.',
            action: FilledButton(
              onPressed: () => _add(context, profile, reload),
              child: const Text('Добавить дату'),
            ),
          ),
        for (final (index, entry) in items.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 11),
            child: Surface(
              onTap: () => _showDate(context, entry.item, profile, reload),
              child: Row(
                children: [
                  CalendarTile(entry.next, highlighted: index == 0),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.item.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          [
                            entry.item.shared ? 'Общая дата' : 'Личная дата',
                            if (!entry.item.active) 'Без напоминаний',
                          ].join(' · '),
                          style: mutedText,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Palette.muted),
                ],
              ),
            ),
          ),
      ];
    },
  );

  Future<void> _showDate(
    BuildContext context,
    ImportantDate item,
    Profile profile,
    Future<void> Function() reload,
  ) async {
    final owned = item.ownerId == profile.id;
    final action = await showDialog<_DateAction>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.title),
        content: SingleChildScrollView(
          child: ListBody(
            children: [
              Text('${dayLabel(item.date)} ${item.date.year}'),
              const SizedBox(height: 8),
              Text(
                !item.active
                    ? 'Напоминания выключены'
                    : item.notifyBefore == 0
                    ? 'Напоминание в день события'
                    : 'Напоминание за ${daysLabel(item.notifyBefore)}',
              ),
              if (owned) ...[
                const SizedBox(height: 15),
                if (item.shared || profile.isPaired)
                  OutlinedButton(
                    onPressed: () =>
                        Navigator.pop(dialogContext, _DateAction.share),
                    child: Text(
                      item.shared ? 'Сделать личной' : 'Сделать общей',
                    ),
                  ),
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, _DateAction.delete),
                  child: const Text('Удалить дату'),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Закрыть'),
          ),
          if (owned)
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, _DateAction.edit),
              child: const Text('Изменить'),
            ),
        ],
      ),
    );
    if (action == null || !context.mounted) return;
    try {
      switch (action) {
        case _DateAction.edit:
          final saved = await openEditor(
            context,
            _DateEditor(service: service, profile: profile, existing: item),
          );
          if (!saved) return;
        case _DateAction.share:
          await service.shareDate(item.id, !item.shared, profile);
        case _DateAction.delete:
          final accepted = await confirm(
            context,
            'Удалить дату?',
            'Дата «${item.title}» будет удалена из календаря.',
            'Удалить',
          );
          if (!accepted || !context.mounted) return;
          await service.deleteDate(item.id);
      }
      await reload();
    } catch (error) {
      if (context.mounted) notify(context, errorMessage(error));
      if (error is AppError && error.status == 409) await reload();
    }
  }
}

enum _DateAction { edit, share, delete }

class _DateEditor extends StatefulWidget {
  const _DateEditor({
    required this.service,
    required this.profile,
    this.existing,
  });

  final FmlService service;
  final Profile profile;
  final ImportantDate? existing;

  @override
  State<_DateEditor> createState() => _DateEditorState();
}

class _DateEditorState extends State<_DateEditor> {
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  late bool _active = widget.existing?.active ?? true;
  bool _shared = false;
  String _title = '';
  int _before = 0;

  Future<void> _chooseDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: DateTime(_date.year < 1900 ? _date.year : 1900),
      lastDate: today,
      helpText: 'Когда это произошло?',
    );
    if (selected != null && mounted) setState(() => _date = selected);
  }

  Future<void> _save() {
    final draft = DateDraft(
      title: _title,
      date: _date,
      notifyBefore: _before,
      active: _active,
      shared: _shared,
    );
    final existing = widget.existing;
    return existing == null
        ? widget.service.addDate(draft, widget.profile)
        : widget.service.editDate(existing.id, draft);
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: widget.existing == null ? 'Новая дата' : 'Изменить дату',
    action: 'Сохранить дату',
    submit: _save,
    children: [
      TextFormField(
        initialValue: widget.existing?.title,
        decoration: const InputDecoration(
          labelText: 'Название',
          hintText: 'Например, первая встреча',
        ),
        maxLength: 256,
        validator: requiredText,
        onSaved: (value) => _title = value!.trim(),
      ),
      const SizedBox(height: 5),
      OutlinedButton.icon(
        onPressed: _chooseDate,
        icon: const Icon(Icons.calendar_today_outlined),
        label: Text('${dayLabel(_date)} ${_date.year}'),
      ),
      const SizedBox(height: 16),
      TextFormField(
        initialValue: '${widget.existing?.notifyBefore ?? 0}',
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'За сколько дней напомнить',
          helperText: '0 — напомнить в день события',
        ),
        validator: (value) {
          final days = int.tryParse(value?.trim() ?? '');
          return days == null || days < 0 || days > 366
              ? 'Введите число от 0 до 366.'
              : null;
        },
        onSaved: (value) => _before = int.parse(value!.trim()),
      ),
      const SizedBox(height: 10),
      if (widget.existing != null)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _active,
          onChanged: (value) => setState(() => _active = value),
          title: const Text('Напоминания'),
        )
      else if (widget.profile.isPaired)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _shared,
          onChanged: (value) => setState(() => _shared = value),
          title: const Text('Общая дата'),
          subtitle: const Text('Партнёр увидит её в своём календаре.'),
        ),
    ],
  );
}
