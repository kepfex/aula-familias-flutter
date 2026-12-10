import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/api_config.dart';
import 'token_store.dart';

class SecureTokenStore implements TokenStore {
  final _storage = const FlutterSecureStorage();
  // Cada servidor tiene su propio JWT.
  final _key = 'session.${Uri.encodeComponent(ApiConfig.baseUrl)}';

  Future<String> installationKey() async {
    final key = 'installation.${Uri.encodeComponent(ApiConfig.baseUrl)}';
    final saved = await _storage.read(key: key);
    if (saved != null) return saved;
    final random = Random.secure();
    final secret = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await _storage.write(key: key, value: secret);
    return secret;
  }

  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}
