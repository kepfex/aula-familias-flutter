import 'package:aula_familias/core/config/api_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dev y las pruebas locales usan la API de desarrollo', () {
    expect(ApiConfig.resolveBaseUrl('dev', ''), ApiConfig.developmentUrl);
    expect(ApiConfig.resolveBaseUrl(null, ''), ApiConfig.developmentUrl);
    expect(
      ApiConfig.resolveBaseUrl('dev', 'https://api-dev.example.org/api'),
      'https://api-dev.example.org/api',
    );
  });

  test('prod usa siempre la API institucional', () {
    expect(ApiConfig.resolveBaseUrl('prod', ''), ApiConfig.productionUrl);
    expect(
      ApiConfig.resolveBaseUrl('prod', ApiConfig.productionUrl),
      ApiConfig.productionUrl,
    );
    expect(
      () => ApiConfig.resolveBaseUrl('prod', ApiConfig.developmentUrl),
      throwsStateError,
    );
  });

  test('dev no puede apuntar al dominio de produccion', () {
    for (final url in [
      ApiConfig.productionUrl,
      'https://API.AURELIOCARDENAS.SPACE/api',
      'https://api.aureliocardenas.space./api',
    ]) {
      expect(() => ApiConfig.resolveBaseUrl('dev', url), throwsStateError);
    }
  });

  test('rechaza valores incorrectos', () {
    expect(() => ApiConfig.resolveBaseUrl('otro', ''), throwsStateError);
    expect(
      () => ApiConfig.resolveBaseUrl('dev', 'ftp://example.org/api'),
      throwsStateError,
    );
    expect(
      () => ApiConfig.resolveBaseUrl('dev', 'https://example.org/api/'),
      throwsStateError,
    );
  });

  test('cada variante exige su propio proyecto Firebase', () {
    expect(ApiConfig.firebaseProjectFor('dev'), 'aula-familias-dev');
    expect(ApiConfig.firebaseProjectFor('prod'), 'aula-familias-acp-prod');
    expect(() => ApiConfig.firebaseProjectFor(null), throwsStateError);
  });
}
