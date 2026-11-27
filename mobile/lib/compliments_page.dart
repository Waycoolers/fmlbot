import 'package:flutter/material.dart';

import 'fml_service.dart';
import 'models.dart';
import 'ui.dart';

class ComplimentsPage extends StatefulWidget {
  const ComplimentsPage({
    super.key,
    required this.service,
    required this.openProfile,
  });

  final FmlService service;
  final VoidCallback openProfile;

  @override
  State<ComplimentsPage> createState() => _ComplimentsPageState();
}

class _ComplimentsPageState extends State<ComplimentsPage> {
  bool _received = true;
  bool _busy = false;

  Future<void> _compose(Future<void> Function() reload) async {
    final saved = await editText(
      context,
      title: 'Новый комплимент',
      label: 'Тёплые слова',
      hint: 'Что вам нравится в партнёре?',
      action: 'Сохранить комплимент',
      limit: 2000,
      lines: 4,
      submit: widget.service.addCompliment,
    );
    if (!mounted || !saved) return;
    notify(context, 'Комплимент добавлен.');
    if (_received) {
      setState(() => _received = false);
    } else {
      await reload();
    }
  }

  Future<void> _receive(Future<void> Function() reload) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final text = await widget.service.receiveCompliment();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.favorite_rounded, color: Palette.plum),
          title: const Text('Для вас'),
          content: SingleChildScrollView(
            child: Text(text, style: titleStyle(23).copyWith(height: 1.25)),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      );
      await reload();
    } catch (error) {
      if (mounted) notify(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Compliment item, Future<void> Function() reload) async {
    final accepted = await confirm(
      context,
      'Удалить комплимент?',
      'Он исчезнет из списка и из очереди доставки.',
      'Удалить',
    );
    if (!accepted || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.deleteCompliment(item.id);
      await reload();
    } catch (error) {
      if (mounted) notify(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final received = _received;
    return DataPage(
      key: ValueKey(received),
      load: () => (
        widget.service.me(),
        widget.service.compliments(received: received),
      ).wait,
      buildContent: (context, data, reload) {
        final (profile, items) = data;
        return [
          PageTitle(
            'Тёплые слова',
            action: IconButton.filledTonal(
              tooltip: 'Написать комплимент',
              onPressed: _busy ? null : () => _compose(reload),
              icon: const Icon(Icons.edit_outlined),
            ),
          ),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Полученные')),
              ButtonSegment(value: false, label: Text('Мои')),
            ],
            selected: {received},
            onSelectionChanged: _busy
                ? null
                : (value) => setState(() => _received = value.single),
          ),
          const SizedBox(height: 16),
          if (received && profile.isPaired) ...[
            FilledButton.icon(
              onPressed: _busy ? null : () => _receive(reload),
              icon: const Icon(Icons.favorite_border_rounded),
              label: Text(_busy ? 'Открываем…' : 'Открыть комплимент'),
            ),
            const SizedBox(height: 14),
          ],
          if (items.isEmpty)
            EmptyState(
              Icons.mark_email_unread_outlined,
              received
                  ? 'Здесь будут тёплые слова'
                  : 'Ваших комплиментов пока нет',
              received
                  ? profile.isPaired
                        ? 'Откройте комплимент, когда партнёр оставит для вас послание.'
                        : 'Подключите пару, чтобы получать комплименты.'
                  : 'Напишите комплимент. Он сохранится в очереди для партнёра.',
              action: received
                  ? profile.isPaired
                        ? null
                        : OutlinedButton(
                            onPressed: widget.openProfile,
                            child: const Text('Подключить пару'),
                          )
                  : OutlinedButton(
                      onPressed: _busy ? null : () => _compose(reload),
                      child: const Text('Написать комплимент'),
                    ),
            ),
          for (final (index, item) in items.reversed.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Surface(
                color: received && index == 0
                    ? Palette.paleRose
                    : Palette.white,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (received) ...[
                      Row(
                        children: [
                          const Icon(
                            Icons.format_quote_rounded,
                            color: Palette.plum,
                            size: 25,
                          ),
                          const Spacer(),
                          if (index == 0)
                            const Icon(
                              Icons.favorite_border_rounded,
                              color: Palette.plum,
                              size: 17,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      item.text,
                      style: titleStyle(
                        received && index == 0 ? 23 : 21,
                      ).copyWith(height: 1.25),
                    ),
                    if (!received) ...[
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          StatusLabel(
                            item.sent ? 'Получен' : 'В очереди',
                            positive: item.sent,
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Удалить комплимент',
                            onPressed: _busy
                                ? null
                                : () => _delete(item, reload),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ];
      },
    );
  }
}
