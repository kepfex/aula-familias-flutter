import 'dart:convert';

import '../../core/network/api_client.dart';
import '../../core/storage/token_store.dart';
import 'session.dart';

class AuthService {
  final ApiClient api;
  final TokenStore store;
  final Future<String> Function()? installationKey;
  AuthService(this.api, this.store, {this.installationKey});

  Future<T> _storage<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on Exception {
      throw const ApiError(
        'No se pudo acceder al almacenamiento seguro. Reintenta.',
      );
    }
  }

  Future<bool> _retryLogout() async {
    final raw = await _storage(store.read);
    if (raw == null || !raw.startsWith('{"pending_logout":')) return false;
    final pending = jsonDecode(raw)['pending_logout'] as String;
    if (await _revoke('', pending)) await forget();
    return true;
  }

  // M5 almacenaba solo el JWT. Se conserva hasta que venza o se cierre sesión.
  Future<({String access, String? refresh})?> _read() async {
    final raw = await _storage(store.read);
    if (raw == null) return null;
    if (!raw.startsWith('{')) return (access: raw, refresh: null);
    try {
      final pair = jsonDecode(raw);
      if (pair is Map &&
          pair['token'] is String &&
          pair['refresh_token'] is String) {
        return (
          access: pair['token'] as String,
          refresh: pair['refresh_token'] as String,
        );
      }
    } on FormatException {
      // Se elimina la credencial corrupta al restaurar.
    }
    throw const ApiError('Sesión inválida. Vuelve a ingresar.', 401);
  }

  Future<bool> _revoke(String access, String? refresh) async {
    try {
      await api.request(
        refresh == null ? '/auth/logout' : '/mobile/auth/logout',
        token: refresh ?? access,
        body: {},
      );
      return true;
    } on ApiError catch (e) {
      return refresh == null && e.status == 401;
    }
  }

  Future<Session> _accept(Map<String, dynamic> data) async {
    final access = data['token'];
    final refresh = data['refresh_token'];
    if (access is! String || refresh is! String || refresh.isEmpty) {
      throw const ApiError('Faltan las credenciales de sesión móvil.');
    }
    try {
      final session = Session.fromProfile(access, data);
      // Una sola escritura evita combinar credenciales de distintas generaciones.
      await _storage(
        () => store.write(
          jsonEncode({'token': access, 'refresh_token': refresh}),
        ),
      );
      return session;
    } on ApiError {
      await _revoke(access, refresh);
      rethrow;
    }
  }

  Future<Session> login(String email, String password) async {
    await _retryLogout();
    final data = await api.request(
      '/mobile/auth/login',
      body: {
        'email': email.trim(),
        'password': password,
        if (installationKey != null)
          'installation_key': await _storage(installationKey!),
      },
    );
    return _accept(data);
  }

  Future<Session?> restore() async {
    try {
      if (await _retryLogout()) return null;
      final saved = await _read();
      if (saved == null) return null;
      try {
        final me = await api.request('/auth/me', token: saved.access);
        return Session.fromProfile(saved.access, me);
      } on ApiError catch (e) {
        if (e.status != 401 || saved.refresh == null) rethrow;
        return await _rotate(saved.refresh!);
      }
    } on ApiError catch (e) {
      if (e.status == 401 || e.status == 403) await forget();
      rethrow;
    }
  }

  Future<Session>? _pending;

  Future<Session> _rotate(String secret) {
    return _pending ??= _exchange(secret).whenComplete(() => _pending = null);
  }

  Future<Session> _exchange(String secret) async {
    final result = await api.request(
      '/mobile/auth/refresh',
      token: secret,
      body: {},
    );
    return _accept(result);
  }

  Future<Session> renewIfNeeded(Session session, {bool force = false}) async {
    final remaining = session.expiresAt.difference(DateTime.now());
    if (!force && remaining > const Duration(minutes: 2)) return session;
    final saved = await _read();
    if (saved == null || saved.access != session.token) {
      throw const ApiError('Sesión reemplazada. Vuelve a ingresar.', 401);
    }
    if (saved.refresh == null) {
      if (!force && remaining > Duration.zero) return session;
      throw const ApiError(
        'Vuelve a ingresar para activar la sesión móvil.',
        401,
      );
    }
    return _rotate(saved.refresh!);
  }

  Future<void> forget() => _storage(store.clear);

  Future<bool> logout(Session session) async {
    return closeStoredSession();
  }

  Future<bool> closeStoredSession() async {
    final saved = await _read();
    if (saved == null) return true;
    final refresh = saved.refresh;
    if (refresh == null) {
      await forget();
      return _revoke(saved.access, null);
    }
    await _storage(() => store.write(jsonEncode({'pending_logout': refresh})));
    final confirmed = await _revoke(saved.access, refresh);
    if (confirmed) await forget();
    return confirmed;
  }
}
