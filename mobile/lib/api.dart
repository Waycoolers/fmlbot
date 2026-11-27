import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'fml_service.dart';
import 'models.dart';

final class Backend {
  Backend(String api, String auth)
    : api = _parseAddress(api),
      auth = _parseAddress(auth);

  final Uri api;
  final Uri auth;

  static Uri _parseAddress(String address) {
    final uri = Uri.tryParse(address.trim().replaceFirst(RegExp(r'/+$'), ''));
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.scheme != 'https' && !(kDebugMode && uri.scheme == 'http'))) {
      throw const AppError(
        'Укажите полные адреса серверов, начиная с https://.',
      );
    }
    return uri;
  }

  static Backend? fromBuild() {
    const api = String.fromEnvironment('FML_API_URL');
    const auth = String.fromEnvironment('FML_AUTH_URL');
    return api.isEmpty && auth.isEmpty ? null : Backend(api, auth);
  }

  String get sessionKey => 'fml.session.$api|$auth';
}

final class _Tokens {
  const _Tokens(this.access, this.refresh);

  factory _Tokens.fromJson(Json json) =>
      _Tokens(json['access_token'] as String, json['refresh_token'] as String);

  final String access;
  final String refresh;
}

final class FmlApi implements FmlService {
  FmlApi(
    this.backend, {
    required this.onSessionExpired,
    FlutterSecureStorage storage = const FlutterSecureStorage(),
    http.Client? client,
  }) : _storage = storage,
       _client = client ?? http.Client();

  final Backend backend;
  final VoidCallback onSessionExpired;
  final FlutterSecureStorage _storage;
  final http.Client _client;

  _Tokens? _tokens;
  Future<void>? _refreshing;
  int _sessionVersion = 0;
  bool _signingOut = false;

  Future<void> authenticate(
    String username,
    String password, {
    required bool register,
  }) async {
    try {
      final response = await _request(
        backend.auth,
        'POST',
        register ? '/register' : '/auth/token',
        body: {'username': username, 'password': password},
      );
      final tokens = _Tokens.fromJson(response as Json);
      _sessionVersion++;
      await _saveTokens(tokens);
    } on AppError catch (error) {
      if (!register && (error.status == 401 || error.status == 404)) {
        throw const AppError('Проверьте имя пользователя и пароль.');
      }
      rethrow;
    }
  }

  Future<bool> restore() async {
    final saved = await _storage.read(key: backend.sessionKey);
    if (saved == null || saved.isEmpty) return false;
    _sessionVersion++;
    _tokens = _Tokens('', saved);
    try {
      await _refresh();
      return true;
    } on AppError catch (error) {
      if (error.status == 401) return false;
      rethrow;
    }
  }

  Future<void> signOut() async {
    _signingOut = true;
    try {
      try {
        await _refreshing;
      } catch (_) {
        // A failed refresh must not prevent clearing the local session.
      }
      final token = _tokens?.refresh;
      await _clearTokens();
      if (token == null) return;
      try {
        await _request(
          backend.auth,
          'POST',
          '/auth/revoke',
          body: {'refresh_token': token},
          timeout: const Duration(seconds: 5),
        );
      } on AppError {
        // Local sign-out also works offline.
      }
    } finally {
      _signingOut = false;
    }
  }

  void close() => _client.close();

  Future<void> _saveTokens(_Tokens tokens) async {
    _tokens = tokens;
    await _storage.write(key: backend.sessionKey, value: tokens.refresh);
  }

  Future<void> _clearTokens() {
    _sessionVersion++;
    _tokens = null;
    return _storage.delete(key: backend.sessionKey);
  }

  Future<void> _refresh() => _refreshing ??= _rotate().whenComplete(() {
    _refreshing = null;
  });

  Future<void> _rotate() async {
    final session = _sessionVersion;
    final token = _tokens?.refresh;
    if (token == null || _signingOut) {
      throw const AppError('Войдите в аккаунт снова.', status: 401);
    }
    try {
      final response = await _request(
        backend.auth,
        'POST',
        '/auth/refresh',
        body: {'refresh_token': token},
      );
      if (session != _sessionVersion) {
        throw const AppError('Войдите в аккаунт снова.', status: 401);
      }
      await _saveTokens(_Tokens.fromJson(response as Json));
    } on AppError catch (error) {
      if (session == _sessionVersion &&
          (error.status == 400 || error.status == 401 || error.status == 403)) {
        await _clearTokens();
        onSessionExpired();
        throw const AppError('Сессия закончилась. Войдите снова.', status: 401);
      }
      rethrow;
    }
  }

  _Tokens _activeTokens(int session) {
    final tokens = _tokens;
    if (tokens == null || _signingOut || session != _sessionVersion) {
      throw const AppError('Войдите в аккаунт снова.', status: 401);
    }
    return tokens;
  }

  Future<Object?> _api(
    String method,
    String path, {
    Json? body,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final session = _sessionVersion;
    if (_activeTokens(session).access.isEmpty) await _refresh();
    final sentToken = _activeTokens(session).access;
    Future<Object?> send(String token) => _request(
      backend.api,
      method,
      path,
      body: body,
      token: token,
      timeout: timeout,
    );

    Object? result;
    try {
      result = await send(sentToken);
    } on AppError catch (error) {
      if (error.status != 401) rethrow;
      if (_activeTokens(session).access == sentToken) await _refresh();
      result = await send(_activeTokens(session).access);
    }
    _activeTokens(session);
    return result;
  }

  Future<Object?> _request(
    Uri origin,
    String method,
    String path, {
    Json? body,
    String? token,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final request = http.Request(method, Uri.parse('$origin$path'))
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    try {
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      final content = utf8.decode(response.bodyBytes).trim();
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return content.isEmpty ? null : jsonDecode(content);
      }
      throw _responseError(response.statusCode, content);
    } on TimeoutException {
      throw const AppError('Сервер долго отвечает. Попробуйте ещё раз.');
    } on http.ClientException {
      throw const AppError(
        'Не удалось связаться с сервером. Проверьте подключение.',
      );
    } on FormatException {
      throw const AppError(
        'Сервер вернул неожиданный ответ. Проверьте его адрес.',
      );
    }
  }

  AppError _responseError(int status, String content) {
    var detail = content;
    int? minutes;
    if (content.startsWith('{')) {
      try {
        final json = jsonDecode(content) as Json;
        detail = json['error']?.toString() ?? '';
        minutes = json['minutes'] is int ? json['minutes'] as int : null;
      } on FormatException {
        detail = '';
      }
    }
    final message = switch (detail) {
      'partner has no linked Telegram account' =>
        'Для приглашения на план партнёру нужно привязать Telegram.',
      'daily limit exceeded' => 'На сегодня лимит комплиментов исчерпан.',
      'invalid plan time' => 'Выберите время в будущем, в пределах года.',
      'cannot partner yourself' => 'Приглашение себе отправить нельзя.',
      'username is already taken' => 'Это имя уже занято.',
      'already has partner' => 'У вас уже есть партнёр.',
      'partner already has partner' => 'У этого пользователя уже есть партнёр.',
      'wrong password' when status == 403 => 'Текущий пароль указан неверно.',
      _ => switch (status) {
        400 => 'Проверьте введённые данные.',
        401 => 'Войдите в аккаунт снова.',
        403 => 'Действие сейчас недоступно. Проверьте, что пара подключена.',
        404 => 'Запись уже недоступна или была удалена.',
        409 => 'Данные изменились. Обновите экран и попробуйте снова.',
        410 => 'Пока нет новых комплиментов.',
        429 when minutes != null => 'Повторите через $minutes мин.',
        429 => 'Слишком много запросов. Попробуйте чуть позже.',
        502 => 'Сервер временно недоступен. Попробуйте чуть позже.',
        _ => 'Сервер не смог выполнить запрос. Попробуйте чуть позже.',
      },
    };
    return AppError(message, status: status);
  }

  Future<List<T>> _list<T>(String path, T Function(Json) decode) async {
    final result = await _api('GET', path);
    if (result == null) return [];
    return (result as List).cast<Json>().map(decode).toList();
  }

  @override
  Future<Profile> me() async =>
      Profile.fromJson(await _api('GET', '/users/me') as Json);

  @override
  Future<Profile?> partner() async {
    try {
      return Profile.fromJson(await _api('GET', '/users/partner') as Json);
    } on AppError catch (error) {
      if (error.status == 404) return null;
      rethrow;
    }
  }

  @override
  Future<List<PartnerRequest>> partnerRequests() =>
      _list('/users/pair/requests', PartnerRequest.fromJson);

  @override
  Future<void> invite(String username) async {
    final session = _sessionVersion;
    Profile target;
    try {
      final result = await _api(
        'GET',
        '/users/by-username/${Uri.encodeComponent(username)}',
      );
      target = Profile.fromJson(result as Json);
    } on AppError catch (error) {
      if (error.status == 404) {
        throw const AppError('Пользователь с таким именем не найден.');
      }
      rethrow;
    }
    _activeTokens(session);
    await _api('POST', '/users/pair', body: {'partner_id': target.id});
  }

  @override
  Future<void> answerInvite(int id, {required bool accept}) async {
    final action = accept ? 'accept' : 'decline';
    await _api('POST', '/users/pair/requests/$id/$action');
  }

  @override
  Future<void> unpair() async => _api('PATCH', '/users/unpair');

  @override
  Future<void> rename(String username) async {
    try {
      await _api('PUT', '/users/me', body: {'username': username});
    } on AppError catch (error) {
      if (error.status == 409) throw const AppError('Это имя уже занято.');
      rethrow;
    }
  }

  @override
  Future<void> changePassword(String current, String next) async {
    await _api(
      'PATCH',
      '/users/me/password',
      body: {'old_password': current, 'password': next},
    );
  }

  @override
  Future<String> telegramLink() async {
    final result = await _api('POST', '/users/me/telegram-link') as Json;
    return result['command'] as String;
  }

  @override
  Future<List<Compliment>> compliments({required bool received}) => _list(
    received ? '/compliments/received' : '/compliments',
    Compliment.fromJson,
  );

  @override
  Future<void> addCompliment(String text) async =>
      _api('POST', '/compliments', body: {'text': text});

  @override
  Future<void> deleteCompliment(int id) async =>
      _api('DELETE', '/compliments/$id');

  @override
  Future<String> receiveCompliment() async {
    try {
      final result = await _api('POST', '/compliments/next') as Json;
      return result['text'] as String;
    } on AppError catch (error) {
      if (error.status == 404) {
        throw const AppError('Чтобы открывать комплименты, подключите пару.');
      }
      rethrow;
    }
  }

  @override
  Future<List<ImportantDate>> dates() =>
      _list('/important_dates', ImportantDate.fromJson);

  @override
  Future<void> addDate(DateDraft draft, Profile profile) async {
    await _api(
      'POST',
      '/important_dates',
      body: {
        ...draft.toJson(),
        if (draft.shared) 'expected_pair_version': profile.pairVersion,
      },
    );
  }

  @override
  Future<void> editDate(int id, DateDraft draft) async =>
      _api('PATCH', '/important_dates/$id', body: draft.toJson());

  @override
  Future<void> shareDate(int id, bool shared, Profile profile) async {
    await _api(
      'PATCH',
      '/important_dates/$id/sharing',
      body: {
        'make_shared': shared,
        if (shared) 'expected_pair_version': profile.pairVersion,
      },
    );
  }

  @override
  Future<void> deleteDate(int id) async =>
      _api('DELETE', '/important_dates/$id');

  @override
  Future<List<CouplePlan>> plans() => _list('/plans', CouplePlan.fromJson);

  @override
  Future<CouplePlan> plan(int id) async =>
      CouplePlan.fromJson(await _api('GET', '/plans/$id') as Json);

  @override
  Future<List<PlanCard>> planOptions(Profile profile, String brief) async {
    final response =
        await _api(
              'POST',
              '/plans/options',
              body: {'brief': brief, 'pair': profile.pair},
              timeout: const Duration(seconds: 115),
            )
            as Json;
    return (response['cards'] as List)
        .cast<Json>()
        .map(PlanCard.fromJson)
        .toList();
  }

  @override
  Future<void> proposePlan(
    Profile profile,
    PlanCard card,
    DateTime startsAt,
    String draftId,
  ) async {
    await _api(
      'POST',
      '/plans',
      body: {
        'pair': profile.pair,
        'card': card.toJson(),
        'starts_at': startsAt.toUtc().toIso8601String(),
        'draft_id': draftId,
      },
    );
  }

  @override
  Future<void> changePlan(
    CouplePlan plan,
    PlanAction action, {
    DateTime? startsAt,
  }) async {
    await _api(
      'PATCH',
      '/plans/${plan.id}',
      body: {
        'action': action.name,
        'revision': plan.revision,
        if (startsAt != null) 'starts_at': startsAt.toUtc().toIso8601String(),
      },
    );
  }
}
