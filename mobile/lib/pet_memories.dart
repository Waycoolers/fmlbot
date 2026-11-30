import 'dart:async';

import 'package:flutter/material.dart';

import 'fml_service.dart';
import 'pet_models.dart';
import 'pet_turn_forms.dart';
import 'pet_visual.dart';
import 'ui.dart';

class PetMemoriesPage extends StatefulWidget {
  const PetMemoriesPage({
    super.key,
    required this.service,
    required this.state,
    required this.changed,
    this.shelf = false,
    this.roundId,
    this.openRound,
  });

  final FmlService service;
  final PetState state;
  final ValueChanged<PetState> changed;
  final bool shelf;
  final int? roundId;
  final Future<void> Function(int)? openRound;

  @override
  State<PetMemoriesPage> createState() => _PetMemoriesPageState();
}

class _PetMemoriesPageState extends State<PetMemoriesPage>
    with WidgetsBindingObserver {
  List<PetAlbumEntry>? _entries;
  int? _before;
  String? _error;
  Future<void> Function()? _retry;
  bool _busy = false;
  bool _savedOnly = false;
  bool _petChanged = false;
  int get _id => widget.state.pet!.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _read({bool more = false}) async {
    var page = await widget.service.petAlbum(
      _id,
      before: more ? _before : null,
    );
    final incoming = [...page.entries];
    final target = widget.roundId;
    if (target != null && !more) {
      while (page.nextBefore != null &&
          !incoming.any(
            (entry) => entry.roundId == target && !entry.isSouvenir,
          )) {
        final cursor = page.nextBefore;
        page = await widget.service.petAlbum(_id, before: cursor);
        if (!mounted) return;
        incoming.addAll(page.entries);
        if (page.nextBefore == cursor) break;
      }
    }
    if (!mounted) return;
    setState(() {
      _entries = [if (more) ...?_entries, ...incoming];
      _before = page.nextBefore;
    });
  }

  Future<void> _load({bool more = false}) => _perform(() => _read(more: more));

  Future<void> _refreshAfterConflict() async {
    final next = await widget.service.petState();
    if (!mounted) return;
    widget.changed(next);
    if (widget.state.pair?.matches(next.pair) == true && next.pet?.id == _id) {
      await _read();
      return;
    }
    setState(() {
      _petChanged = true;
      _entries = null;
      _before = null;
    });
  }

  Future<void> _perform(Future<void> Function() operation) async {
    if (_busy || _petChanged) return;
    setState(() {
      _busy = true;
      _error = null;
      _retry = null;
    });
    try {
      await operation();
    } catch (error) {
      if (!mounted) return;
      final status = error is AppError ? error.status : null;
      Future<void> Function()? retry;
      if (status == 409 ||
          error is AppError && error.code == 'pet_album_entry_not_found') {
        try {
          await _refreshAfterConflict();
        } catch (_) {
          retry = _refreshAfterConflict;
        }
      } else if (status == null || status >= 500 || status == 429) {
        retry = operation;
      }
      if (mounted) {
        setState(() {
          _error = errorMessage(error);
          _retry = retry;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pin(PetAlbumEntry item) => _perform(() async {
    final next = await widget.service.setPetShelf(
      widget.state.pair!,
      _id,
      item.id,
      !item.onShelf,
    );
    if (!mounted) return;
    setState(() {
      _entries = [
        for (final entry in _entries ?? const <PetAlbumEntry>[])
          if (entry.id == item.id)
            PetAlbumEntry.fromJson({
              'id': entry.id,
              'kind': entry.kind,
              'content_id': entry.contentId,
              'title': entry.title,
              'text': entry.text,
              'occurred_at': entry.occurredAt.toIso8601String(),
              'round_id': entry.roundId,
              'on_shelf':
                  next.pet?.home?.shelf.any((saved) => saved.id == entry.id) ??
                  false,
            })
          else
            entry,
      ];
    });
    widget.changed(next);
  });

  @override
  Widget build(BuildContext context) {
    final target = widget.roundId;
    final entries = (_entries ?? const <PetAlbumEntry>[])
        .where(
          (entry) =>
              (!widget.shelf ||
                  entry.isSouvenir && (!_savedOnly || entry.onShelf)) &&
              (target == null || entry.roundId == target),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.shelf ? 'Полка' : 'Альбом')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (_busy) const LinearProgressIndicator(),
                  if (_error case final String error)
                    PetCardPanel(
                      children: [
                        ErrorText(error),
                        if (_retry case final retry?)
                          OutlinedButton(
                            onPressed: _busy ? null : () => _perform(retry),
                            child: const Text('Повторить'),
                          ),
                      ],
                    ),
                  if (widget.shelf)
                    FilterChip(
                      label: const Text('На полке'),
                      selected: _savedOnly,
                      onSelected: (value) => setState(() => _savedOnly = value),
                    ),
                  if (entries.isEmpty && _entries != null)
                    EmptyState(
                      Icons.book_outlined,
                      widget.shelf ? 'Пока пусто' : 'Пока нет записей',
                      widget.shelf
                          ? 'Здесь будут сувениры из ваших приключений и квизов.'
                          : 'Сюда попадут сказки, взросление и истории прогулок.',
                    ),
                  for (final entry in entries)
                    Padding(
                      key: ValueKey(entry.id),
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Surface(
                        padding: EdgeInsets.zero,
                        child: ExpansionTile(
                          initiallyExpanded:
                              target != null && !entry.isSouvenir,
                          tilePadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            14,
                            0,
                            14,
                            14,
                          ),
                          leading: entry.isSouvenir
                              ? PetKeepsake(entry.contentId, size: 46)
                              : null,
                          title: Text(entry.title, style: titleStyle(20)),
                          subtitle: Text(
                            dayLabel(
                              entry.occurredAt.toUtc().add(
                                const Duration(hours: 3),
                              ),
                            ),
                          ),
                          expandedCrossAxisAlignment:
                              CrossAxisAlignment.stretch,
                          children: [
                            if (entry.kind == 'story')
                              PetStoryText(entry.text)
                            else if (entry.text.isNotEmpty)
                              SelectableText(
                                entry.text,
                                style: const TextStyle(height: 1.45),
                              ),
                            if (entry.isSouvenir)
                              TextButton(
                                onPressed: _busy ? null : () => _pin(entry),
                                child: Text(
                                  entry.onShelf
                                      ? 'Убрать с полки'
                                      : 'Поставить на полку',
                                ),
                              ),
                            if (entry.roundId case final int id)
                              if (widget.openRound != null && !entry.isSouvenir)
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _perform(() async {
                                          await widget.openRound!(id);
                                          if (mounted) await _read();
                                        }),
                                  child: Text(
                                    entry.kind == 'story'
                                        ? 'Читать сказку'
                                        : 'Открыть сцену',
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  if (_before != null && target == null)
                    OutlinedButton(
                      onPressed: _busy ? null : () => _load(more: true),
                      child: const Text('Ещё записи'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
