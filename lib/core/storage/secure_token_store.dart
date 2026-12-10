import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/api_config.dart';
import 'token_store.dart';

class SecureTokenStore implements TokenStore {
  final _storage = const FlutterSecureStorage();
  // Cada servidor tiene su propio JWT.
  final _key = 'session.${Uri.encodeComponent(ApiConfig.baseUrl)}';

  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}
