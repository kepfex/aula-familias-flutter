import 'dart:async';

import 'package:aula_familias/core/network/api_client.dart';
import 'package:aula_familias/features/notifications/device_status.dart';
import 'package:aula_familias/features/notifications/push_diagnostic.dart';
import 'package:aula_familias/features/notifications/push_probe.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class _Gateway implements PushGateway {
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> alreadyAllowed() async => true;
  @override
  Future<bool> allowNotifications() async => true;
  @override
  Future<String?> registrationToken() async => 'test';
  @override
  Stream<String> get tokens => const Stream.empty();
  @override
  Stream<String> get messages => const Stream.empty();
}

void main() {
  test('Distingue red de indisponibilidad temporal de Firebase', () {
    for (final entry in {
      'network-request-failed': 'RED',
      'SERVICE_NOT_AVAILABLE': 'TEMPORAL',
      'unknown': 'TEMPORAL',
    }.entries) {
      final issue = PushDiagnostic.fromFailure(
        PushStage.token,
        FirebaseException(plugin: 'firebase_messaging', code: entry.key),
      );
      expect(issue.code, 'AF-REGISTRO-${entry.value}');
      expect(issue.offerRetry, isTrue);
    }
  });

  test('Distingue sesión, acceso, conflicto y servicio del colegio', () {
    for (final entry in {
      401: 'SESION',
      403: 'ACCESO',
      409: 'DATOS',
      412: 'ALTA',
      422: 'DATOS',
      429: 'SERVICIO',
      503: 'SERVICIO',
    }.entries) {
      final issue = PushDiagnostic.fromFailure(
        PushStage.linking, ApiError('interno', entry.key),
      );
      expect(issue.code, 'AF-VINCULO-${entry.value}');
      expect(issue.offerRetry, ![401, 403, 412].contains(entry.key));
    }
  });

  test('Un error de permiso indica revisar Ajustes del celular', () {
    final issue = PushDiagnostic.fromFailure(
      PushStage.permission, Exception('detalle interno'),
    );
    expect(issue.code, 'AF-PERMISO-CONSULTA');
    expect(issue.guidance, contains('Ajustes de Android'));
  });

  test('Un token vacío y una espera agotada tienen diagnósticos diferentes', () {
    expect(PushDiagnostic.fromFailure(PushStage.token, const EmptyPushToken()).code,
        'AF-REGISTRO-TEMPORAL');
    expect(PushDiagnostic.fromFailure(PushStage.token, TimeoutException('test')).code,
        'AF-REGISTRO-ESPERA');
  });

  test('Los mensajes y códigos no incluyen detalles privados de excepciones', () {
    final issue = PushDiagnostic.fromFailure(
      PushStage.token,
      FirebaseException(
        plugin: 'firebase_messaging', code: 'raw-secret', message: 'raw-token',
      ),
    );
    final displayed = '${issue.code} ${issue.message} ${issue.guidance}';
    expect(displayed, isNot(contains('raw-secret')));
    expect(displayed, isNot(contains('raw-token')));
  });

  test('ApiClient no ofrece instrucciones de desarrollo al fallar la red', () async {
    final api = ApiClient(MockClient((_) async {
      throw http.ClientException('raw-token');
    }));
    await expectLater(api.request('/guardian/push-device'), throwsA(
      isA<ApiError>()
          .having((e) => e.failure, 'failure', ApiFailure.network)
          .having((e) => e.message, 'message', isNot(contains('adb reverse')))
          .having((e) => e.message, 'message', isNot(contains('raw-token'))),
    ));
    expect(PushDiagnostic.fromFailure(PushStage.linking,
      const ApiError('red', null, ApiFailure.network)).code, 'AF-VINCULO-RED');
  });

  test('ApiClient distingue el tiempo de espera', () async {
    final api = ApiClient(MockClient((_) async => throw TimeoutException('test')));
    await expectLater(api.request('/guardian/push-device'), throwsA(
      isA<ApiError>().having((e) => e.failure, 'failure', ApiFailure.timeout),
    ));
  });

  test('ApiClient distingue una respuesta inválida del colegio', () async {
    final api = ApiClient(MockClient((_) async => http.Response('not-json', 200)));
    await expectLater(api.request('/guardian/push-device'), throwsA(
      isA<ApiError>().having((e) => e.failure, 'failure', ApiFailure.invalidResponse),
    ));
  });

  test('El error 422 de vinculación no pide revisar el correo', () async {
    final api = ApiClient(MockClient((_) async => http.Response('{}', 422)));
    await expectLater(api.request('/guardian/push-device'), throwsA(
      isA<ApiError>()
          .having((e) => e.status, 'status', 422)
          .having((e) => e.message, 'message', isNot(contains('correo'))),
    ));
  });

  testWidgets('Un problema de sesión muestra orientación en lugar de reintentar',
      (tester) async {
    final probe = PushProbe(_Gateway(), () {}, (_) async {});
    addTearDown(probe.dispose);
    probe.status = ProbeStatus.failed;
    probe.diagnostic = PushDiagnostic.fromFailure(
      PushStage.linking, const ApiError('raw-token', 412),
    );
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DeviceStatus(probe))));
    expect(find.text('Código de soporte: AF-VINCULO-ALTA'), findsOneWidget);
    expect(find.textContaining('Cierra sesión'), findsOneWidget);
    expect(find.text('Reintentar ahora'), findsNothing);
    expect(find.textContaining('raw-token'), findsNothing);
  });
}
