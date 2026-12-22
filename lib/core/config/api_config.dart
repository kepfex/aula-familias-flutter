import 'package:flutter/services.dart';

abstract final class ApiConfig {
  static const productionUrl = 'https://api.aureliocardenas.space/api';
  static const developmentUrl = 'http://127.0.0.1:8000/api';
  static const _configuredUrl = String.fromEnvironment('API_URL');
  static const timeout = Duration(seconds: 15);

  static String get baseUrl => resolveBaseUrl(appFlavor, _configuredUrl);

  // flutter test no tiene variante; conserva el valor de desarrollo.
  static String resolveBaseUrl(String? flavor, String configured) {
    if (flavor == 'prod') {
      if (configured.isNotEmpty && configured != productionUrl) {
        throw StateError('La variante prod exige la API de producción.');
      }
      return productionUrl;
    }
    if (flavor != null && flavor != 'dev') {
      throw StateError('Variante de aplicación desconocida.');
    }
    final url = configured.isEmpty ? developmentUrl : configured;
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !const {'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        url.endsWith('/')) {
      throw StateError('API_URL no es una URL de desarrollo válida.');
    }
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if (host == Uri.parse(productionUrl).host) {
      throw StateError('Usa la variante prod para la API institucional.');
    }
    return url;
  }

  static String firebaseProjectFor(String? flavor) => switch (flavor) {
    'prod' => 'aula-familias-acp-prod',
    'dev' => 'aula-familias-dev',
    _ => throw StateError('Selecciona la variante dev o prod.'),
  };
}
