import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'compliments_page.dart';
import 'dates_page.dart';
import 'demo_service.dart';
import 'fml_service.dart';
import 'home_page.dart';
import 'plans_page.dart';
import 'profile_page.dart';
import 'ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TogetherApp());
}

class TogetherApp extends StatefulWidget {
  const TogetherApp({super.key});

  @override
  State<TogetherApp> createState() => _TogetherAppState();
}

class _TogetherAppState extends State<TogetherApp> {
  static const _backendKey = 'fml.backend';
  static const _storage = FlutterSecureStorage();
  final _navigator = GlobalKey<NavigatorState>();
  Backend? _backend;
  FmlApi? _api;
  FmlService? _service;
  String? _restoreError;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    _api?.close();
    super.dispose();
  }

  FmlApi _newApi(Backend backend) {
    late final FmlApi api;
    api = FmlApi(
      backend,
      onSessionExpired: () {
        if (mounted && identical(_service, api)) _leave();
      },
    );
    return api;
  }

  Future<void> _restore() async {
    setState(() {
      _loading = true;
      _restoreError = null;
    });
    try {
      final saved = await _storage.read(key: _backendKey);
      final data = saved == null
          ? null
          : jsonDecode(saved) as Map<String, dynamic>;
      final backend = data == null
          ? Backend.fromBuild()
          : Backend(data['api'] as String, data['auth'] as String);
      if (!mounted || backend == null) return;
      final api = _newApi(backend);
      _api?.close();
      _api = api;
      _backend = backend;
      final signedIn = await api.restore();
      if (signedIn && mounted) _service = api;
    } catch (error) {
      if (mounted) _restoreError = errorMessage(error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _configure(BuildContext context) async {
    String api = _backend?.api.toString() ?? '';
    String auth = _backend?.auth.toString() ?? '';
    await openEditor(
      context,
      FormPage(
        title: 'Подключение к FMLBot',
        action: 'Сохранить адреса',
        submit: () async {
          final backend = Backend(api, auth);
          await _storage.write(
            key: _backendKey,
            value: jsonEncode({
              'api': backend.api.toString(),
              'auth': backend.auth.toString(),
            }),
          );
          if (!mounted) return;
          _api?.close();
          setState(() {
            _backend = backend;
            _api = _newApi(backend);
            _restoreError = null;
          });
        },
        children: [
          const Text(
            'Укажите адреса API и сервиса входа вашего FMLBot.',
            style: mutedText,
          ),
          const SizedBox(height: 16),
          TextFormField(
            initialValue: api,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Адрес API',
              hintText: 'https://',
            ),
            validator: requiredText,
            onSaved: (value) => api = value!,
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: auth,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Адрес сервиса входа',
              hintText: 'https://',
            ),
            validator: requiredText,
            onSaved: (value) => auth = value!,
          ),
        ],
      ),
    );
  }

  Future<void> _authenticate(
    BuildContext context,
    String username,
    String password,
    bool register,
  ) async {
    if (_api == null) await _configure(context);
    final api = _api;
    if (!mounted || api == null) return;
    await api.authenticate(username, password, register: register);
    TextInput.finishAutofillContext();
    if (mounted) setState(() => _service = api);
  }

  Future<void> _signOut() async {
    final service = _service;
    if (service is FmlApi) await service.signOut();
    if (mounted) _leave();
  }

  void _leave() {
    _navigator.currentState?.popUntil((route) => route.isFirst);
    setState(() => _service = null);
  }

  @override
  Widget build(BuildContext context) {
    final service = _service;
    return MaterialApp(
      title: 'Вместе',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      navigatorKey: _navigator,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: child!,
      ),
      home: _loading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : service == null
          ? _SignInPage(
              restoreError: _restoreError,
              retry: _restore,
              configure: _configure,
              authenticate: _authenticate,
              openDemo: () => setState(() => _service = DemoService()),
            )
          : _AppShell(
              service: service,
              demo: service is DemoService,
              signOut: _signOut,
            ),
    );
  }
}

class _SignInPage extends StatefulWidget {
  const _SignInPage({
    required this.restoreError,
    required this.retry,
    required this.configure,
    required this.authenticate,
    required this.openDemo,
  });

  final String? restoreError;
  final VoidCallback retry;
  final Future<void> Function(BuildContext) configure;
  final Future<void> Function(BuildContext, String, String, bool) authenticate;
  final VoidCallback openDemo;

  @override
  State<_SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<_SignInPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.authenticate(
        context,
        _username.text.trim(),
        _password.text,
        _register,
      );
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _help() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Вход из Telegram'),
        content: const Text(
          'Войдите с именем и паролем, которые вы получили при регистрации в боте. '
          'Чтобы получить новый пароль, откройте настройки аккаунта в боте и нажмите «Не помню пароль».',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Понятно'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            shrinkWrap: true,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: AppMark(size: 62),
              ),
              const SizedBox(height: 17),
              Text('Вместе', style: titleStyle(49)),
              const SizedBox(height: 8),
              const Text(
                'Важные даты, тёплые слова и планы на двоих.',
                style: mutedText,
              ),
              const SizedBox(height: 25),
              if (widget.restoreError != null) ...[
                ErrorText(widget.restoreError!),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _busy ? null : widget.retry,
                    child: const Text('Повторить вход'),
                  ),
                ),
              ],
              Surface(
                padding: const EdgeInsets.all(17),
                child: AutofillGroup(
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _register ? 'Создать аккаунт' : 'Войти в FMLBot',
                          style: titleStyle(25),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          enabled: !_busy,
                          controller: _username,
                          decoration: const InputDecoration(
                            labelText: 'Имя в FMLBot',
                            counterText: '',
                          ),
                          maxLength: 255,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.username],
                          validator: requiredText,
                        ),
                        const SizedBox(height: 11),
                        TextFormField(
                          enabled: !_busy,
                          controller: _password,
                          obscureText: !_showPassword,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          autofillHints: [
                            _register
                                ? AutofillHints.newPassword
                                : AutofillHints.password,
                          ],
                          onFieldSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Пароль',
                            suffixIcon: IconButton(
                              tooltip: _showPassword
                                  ? 'Скрыть пароль'
                                  : 'Показать пароль',
                              onPressed: () => setState(
                                () => _showPassword = !_showPassword,
                              ),
                              icon: Icon(
                                _showPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                          validator: _register
                              ? validatePassword
                              : requiredText,
                        ),
                        if (!_register)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: _help,
                              child: const Text('Где взять пароль?'),
                            ),
                          )
                        else
                          const SizedBox(height: 12),
                        if (_error != null) ...[
                          ErrorText(_error!),
                          const SizedBox(height: 10),
                        ],
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: Text(
                            _busy
                                ? 'Подождите…'
                                : _register
                                ? 'Зарегистрироваться'
                                : 'Войти',
                          ),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                  _register = !_register;
                                  _error = null;
                                }),
                          child: Text(
                            _register ? 'Уже есть аккаунт' : 'Создать аккаунт',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy ? null : widget.openDemo,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Открыть деморежим'),
              ),
              TextButton.icon(
                onPressed: _busy ? null : () => widget.configure(context),
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: const Text('Настроить подключение'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AppShell extends StatefulWidget {
  const _AppShell({
    required this.service,
    required this.demo,
    required this.signOut,
  });

  final FmlService service;
  final bool demo;
  final Future<void> Function() signOut;

  @override
  State<_AppShell> createState() => _AppShellState();
}

enum _Tab { home, dates, compliments, plans, profile }

class _AppShellState extends State<_AppShell> {
  _Tab _tab = _Tab.home;

  void _open(_Tab tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final screen = switch (_tab) {
      _Tab.home => HomePage(
        service: service,
        openDates: () => _open(_Tab.dates),
        openCompliments: () => _open(_Tab.compliments),
        openPlans: () => _open(_Tab.plans),
        openProfile: () => _open(_Tab.profile),
      ),
      _Tab.dates => DatesPage(service: service),
      _Tab.compliments => ComplimentsPage(
        service: service,
        openProfile: () => _open(_Tab.profile),
      ),
      _Tab.plans => PlansPage(
        service: service,
        openProfile: () => _open(_Tab.profile),
      ),
      _Tab.profile => ProfilePage(
        service: service,
        demo: widget.demo,
        signOut: widget.signOut,
      ),
    };
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Row(
                    children: [
                      const AppMark(),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Вместе',
                          style: titleStyle(26),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.demo) const StatusLabel('Деморежим'),
                    ],
                  ),
                ),
                Expanded(child: screen),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: ColoredBox(
        color: Palette.white,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: NavigationBar(
              selectedIndex: _tab.index,
              onDestinationSelected: (index) => _open(_Tab.values[index]),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Главная',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month_rounded),
                  label: 'Даты',
                ),
                NavigationDestination(
                  icon: Icon(Icons.favorite_border_rounded),
                  selectedIcon: Icon(Icons.favorite_rounded),
                  label: 'Слова',
                ),
                NavigationDestination(
                  icon: Icon(Icons.auto_awesome_outlined),
                  selectedIcon: Icon(Icons.auto_awesome_rounded),
                  label: 'Планы',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Профиль',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
