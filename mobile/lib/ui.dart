import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'fml_service.dart';
import 'models.dart';

abstract final class Palette {
  static const paper = Color(0xFFFCF6EF);
  static const white = Color(0xFFFFFCF8);
  static const ink = Color(0xFF331F26);
  static const muted = Color(0xFF725B62);
  static const plum = Color(0xFF7E3B54);
  static const berry = Color(0xFF54263C);
  static const rose = Color(0xFFF6E3E8);
  static const sand = Color(0xFFF5E8D8);
  static const paleRose = Color(0xFFFFF4F6);
  static const paleSand = Color(0xFFFFF9EF);
  static const line = Color(0xFFE6D7D3);
  static const green = Color(0xFF2E684D);
  static const greenLight = Color(0xFFE1EEE4);
}

ThemeData appTheme() {
  final colors = ColorScheme.fromSeed(seedColor: Palette.plum).copyWith(
    primary: Palette.plum,
    onPrimary: Colors.white,
    surface: Palette.white,
    onSurface: Palette.ink,
    onSurfaceVariant: Palette.muted,
    outline: Palette.line,
    outlineVariant: Palette.line,
    secondaryContainer: Palette.rose,
    onSecondaryContainer: Palette.berry,
  );
  final base = ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: Palette.paper,
    useMaterial3: true,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: Palette.ink,
      displayColor: Palette.ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.paper,
      foregroundColor: Palette.ink,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Palette.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Palette.rose,
      height: 69,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          color: states.contains(WidgetState.selected)
              ? Palette.berry
              : Palette.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: Palette.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Palette.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Palette.line),
      ),
    ),
  );
}

TextStyle titleStyle(double size, {Color color = Palette.ink}) => TextStyle(
  fontFamily: 'serif',
  fontSize: size,
  letterSpacing: -0.8,
  height: 1.08,
  fontWeight: FontWeight.w600,
  color: color,
);

const mutedText = TextStyle(color: Palette.muted, height: 1.4);

class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Palette.plum, Palette.berry],
      ),
      borderRadius: BorderRadius.circular(size * 0.30),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          left: size * 0.21,
          top: size * 0.27,
          child: Icon(
            Icons.favorite_rounded,
            size: size * 0.53,
            color: const Color(0xFFFFDEC8),
          ),
        ),
        Positioned(
          right: size * 0.14,
          bottom: size * 0.20,
          child: Icon(
            Icons.favorite_border_rounded,
            size: size * 0.44,
            color: const Color(0xFFFFAAC0),
          ),
        ),
      ],
    ),
  );
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 7, bottom: 13),
    child: Row(
      children: [
        Expanded(child: Text(title, style: titleStyle(32))),
        if (action != null) ...[const SizedBox(width: 8), action!],
      ],
    ),
  );
}

class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.child,
    this.onTap,
    this.color = Palette.white,
    this.padding = const EdgeInsets.all(17),
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(22)),
      side: BorderSide(color: Palette.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class TileIcon extends StatelessWidget {
  const TileIcon(this.icon, {super.key, this.color = Palette.rose});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 45,
    height: 45,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(icon, color: Palette.berry, size: 23),
  );
}

class PairAvatars extends StatelessWidget {
  const PairAvatars(
    this.first,
    this.second, {
    super.key,
    required this.service,
  });

  final Profile first;
  final Profile second;
  final FmlService service;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 65,
      height: 40,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          AccountAvatar(first, service: service),
          Positioned(
            right: 0,
            child: AccountAvatar(second, service: service, light: true),
          ),
        ],
      ),
    ),
  );
}

class AccountAvatar extends StatefulWidget {
  const AccountAvatar(
    this.profile, {
    super.key,
    required this.service,
    this.size = 38,
    this.light = false,
  });

  final Profile profile;
  final FmlService service;
  final double size;
  final bool light;

  @override
  State<AccountAvatar> createState() => _AccountAvatarState();
}

class _AccountAvatarState extends State<AccountAvatar> {
  late var _photo = _load();

  Future<Uint8List?>? _load() {
    final url = widget.profile.avatar.url;
    return url == null ? null : widget.service.avatarImage(url);
  }

  @override
  void didUpdateWidget(covariant AccountAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.avatar.url != widget.profile.avatar.url ||
        oldWidget.service != widget.service) {
      _photo = _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final initials = profile.username
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    final fallback = Padding(
      padding: const EdgeInsets.all(5),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          initials.isEmpty ? '?' : initials,
          style: titleStyle(
            widget.size * 0.55,
            color: widget.light ? Palette.berry : Palette.white,
          ),
        ),
      ),
    );
    return Container(
      width: widget.size,
      height: widget.size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: widget.light ? Palette.rose : Palette.plum,
        shape: BoxShape.circle,
        border: Border.all(color: Palette.white, width: 2),
      ),
      child: ClipOval(
        child: switch (profile.avatar.preset) {
          final AvatarPreset preset => Image.asset(
            preset.asset,
            width: widget.size,
            height: widget.size,
            fit: BoxFit.cover,
            cacheWidth: (widget.size * MediaQuery.devicePixelRatioOf(context))
                .ceil(),
            excludeFromSemantics: true,
            errorBuilder: (context, error, stackTrace) => fallback,
          ),
          null when _photo != null => FutureBuilder<Uint8List?>(
            key: ValueKey(profile.avatar.url),
            future: _photo,
            builder: (context, snapshot) => switch (snapshot.data) {
              final Uint8List bytes => Image.memory(
                bytes,
                width: widget.size,
                height: widget.size,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (context, error, stackTrace) => fallback,
              ),
              _ => fallback,
            },
          ),
          _ => fallback,
        },
      ),
    );
  }
}

class CalendarTile extends StatelessWidget {
  const CalendarTile(this.date, {super.key, this.highlighted = false});

  final DateTime date;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final color = highlighted ? Palette.white : Palette.berry;
    return Semantics(
      label: dayLabel(date),
      excludeSemantics: true,
      child: Container(
        width: 54,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: highlighted ? Palette.plum : Palette.rose,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${date.day}', style: titleStyle(23, color: color)),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                shortMonths[date.month - 1],
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatusLabel extends StatelessWidget {
  const StatusLabel(this.label, {super.key, this.positive = false});

  final String label;
  final bool positive;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: positive ? Palette.greenLight : Palette.rose,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: positive ? Palette.green : Palette.berry,
        ),
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.title, this.text, {super.key, this.action});

  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Surface(
    padding: const EdgeInsets.all(25),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TileIcon(icon),
        const SizedBox(height: 14),
        Text(title, style: titleStyle(24)),
        const SizedBox(height: 8),
        Text(text, style: mutedText),
        if (action != null) ...[const SizedBox(height: 14), action!],
      ],
    ),
  );
}

class DataPage<T> extends StatefulWidget {
  const DataPage({
    super.key,
    required this.load,
    required this.buildContent,
    this.header,
    this.footer,
  });

  final Future<T> Function() load;
  final List<Widget> Function(BuildContext, T, Future<void> Function())
  buildContent;
  final Widget? header;
  final Widget? footer;

  @override
  State<DataPage<T>> createState() => _DataPageState<T>();
}

class _DataPageState<T> extends State<DataPage<T>> {
  late Future<T> _future = widget.load();

  Future<void> _reload() async {
    if (!mounted) return;
    final future = widget.load();
    setState(() {
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      // The FutureBuilder renders the error with a retry action.
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _reload,
    child: FutureBuilder<T>(
      future: _future,
      builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ?widget.header,
          if (snapshot.connectionState != ConnectionState.done)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (snapshot.hasError)
            EmptyState(
              Icons.cloud_off_outlined,
              'Не удалось загрузить',
              errorMessage(snapshot.error!),
              action: OutlinedButton(
                onPressed: _reload,
                child: const Text('Повторить'),
              ),
            )
          else
            ...widget.buildContent(context, snapshot.data as T, _reload),
          ?widget.footer,
        ],
      ),
    ),
  );
}

class FormPage extends StatefulWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.action,
    required this.submit,
    required this.children,
  });

  final String title;
  final String action;
  final Future<void> Function() submit;
  final List<Widget> children;

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    final form = _form.currentState!;
    if (_busy || !form.validate()) return;
    form.save();
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.submit();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = errorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  AbsorbPointer(
                    absorbing: _busy,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: widget.children,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    ErrorText(_error!),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(_busy ? 'Подождите…' : widget.action),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class ErrorText extends StatelessWidget {
  const ErrorText(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

Future<bool> openEditor(BuildContext context, Widget page) async =>
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => page, fullscreenDialog: true),
    ) ??
    false;

Future<bool> editText(
  BuildContext context, {
  required String title,
  required String label,
  required String action,
  required Future<void> Function(String) submit,
  String? initial,
  String? hint,
  int lines = 1,
  int limit = 255,
}) {
  var value = '';
  return openEditor(
    context,
    FormPage(
      title: title,
      action: action,
      submit: () => submit(value),
      children: [
        TextFormField(
          initialValue: initial,
          autofocus: true,
          minLines: lines,
          maxLines: lines == 1 ? 1 : lines + 3,
          maxLength: limit,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            alignLabelWithHint: lines > 1,
            counterText: lines == 1 ? '' : null,
          ),
          validator: requiredText,
          onSaved: (text) => value = text!.trim(),
        ),
      ],
    ),
  );
}

String? requiredText(String? value) =>
    (value?.trim().isEmpty ?? true) ? 'Заполните это поле.' : null;

String? validatePassword(String? value) {
  final password = value ?? '';
  if (!RegExp(r'^[!-~]{8,32}$').hasMatch(password) ||
      !RegExp('[a-z]').hasMatch(password) ||
      !RegExp('[A-Z]').hasMatch(password) ||
      !RegExp('[0-9]').hasMatch(password)) {
    return '8–32 символа, латинские буквы в обоих регистрах и цифра.';
  }
  return null;
}

void notify(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String text,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Назад'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

const _months = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

const shortMonths = [
  'янв',
  'фев',
  'мар',
  'апр',
  'май',
  'июн',
  'июл',
  'авг',
  'сен',
  'окт',
  'ноя',
  'дек',
];

String dayLabel(DateTime date) => '${date.day} ${_months[date.month - 1]}';

String timeLabel(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: true,
    );

DateTime nextAnniversary(ImportantDate item, DateTime now) {
  final today = DateUtils.dateOnly(now);
  DateTime inYear(int year) {
    final limit = DateUtils.getDaysInMonth(year, item.date.month);
    final day = item.date.day > limit ? limit : item.date.day;
    return DateTime(year, item.date.month, day);
  }

  final thisYear = inYear(today.year);
  return thisYear.isBefore(today) ? inYear(today.year + 1) : thisYear;
}

List<({ImportantDate item, DateTime next})> upcomingDates(
  List<ImportantDate> dates,
  DateTime now,
) =>
    dates.map((item) => (item: item, next: nextAnniversary(item, now))).toList()
      ..sort((left, right) {
        final order = left.next.compareTo(right.next);
        return order == 0 ? left.item.id.compareTo(right.item.id) : order;
      });

int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

String daysLabel(int days) {
  final count = days % 100;
  final last = days % 10;
  final word = count >= 11 && count <= 14
      ? 'дней'
      : switch (last) {
          1 => 'день',
          2 || 3 || 4 => 'дня',
          _ => 'дней',
        };
  return '$days $word';
}
