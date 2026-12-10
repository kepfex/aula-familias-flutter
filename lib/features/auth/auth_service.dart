import '../../core/network/api_client.dart';
import '../../core/storage/token_store.dart';
import 'session.dart';

class AuthService {
  final ApiClient api;
  final TokenStore store;
  AuthService(this.api, this.store);

  Future<T> _storage<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on Exception {
      throw const ApiError(
        'No se pudo acceder al almacenamiento seguro. Reintenta.',
      );
    }
  }

  Future<bool> _revoke(String token) async {
    try {
      await api.request('/auth/logout', token: token, body: {});
      return true;
    } on ApiError catch (e) {
      return e.status == 401;
    }
  }

  Future<Session> _accept(Map<String, dynamic> result) async {
    final token = result['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiError('Falta el JWT.');
    }
    try {
      final me = await api.request('/auth/me', token: token);
      final session = Session.fromProfile(token, me);
      await _storage(() => store.write(token));
      return session;
    } on ApiError {
      await _revoke(token);
      rethrow;
    }
  }

  Future<Session> login(String email, String password) async {
    final data = await api.request(
      '/auth/login',
      body: {'email': email.trim(), 'password': password},
    );
    return _accept(data);
  }

  Future<Session?> restore() async {
    final token = await _storage(store.read);
    if (token == null) return null;
    try {
      final me = await api.request('/auth/me', token: token);
      return Session.fromProfile(token, me);
    } on ApiError catch (e) {
      if (e.status == 401 || e.status == 403) await forget();
      rethrow;
    }
  }

  // La ruta Laravel está protegida por auth:api.
  Future<Session> renewIfNeeded(Session session) async {
    final remaining = session.expiresAt.difference(DateTime.now());
    if (remaining > const Duration(minutes: 2)) return session;
    final data = await api.request(
      '/auth/refresh',
      token: session.token,
      body: {},
    );
    return _accept(data);
  }

  Future<void> forget() => _storage(store.clear);

  Future<bool> logout(Session session) async {
    await forget();
    return _revoke(session.token);
  }
}
