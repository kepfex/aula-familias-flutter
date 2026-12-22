import 'dart:async';

import 'package:aula_familias/core/network/api_client.dart';
import 'package:aula_familias/features/notifications/push_probe.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeGateway implements PushGateway {
  bool allowed = true;
  bool offline = false;
  int requests = 0;
  int permissionRequests = 0;
  int tokenFailures = 0;
  Object tokenError = FirebaseException(
    plugin: 'firebase_messaging',
    code: 'unknown',
    message: 'SERVICE_NOT_AVAILABLE',
  );
  final updates = StreamController<String>.broadcast(sync: true);
  final notices = StreamController<String>.broadcast(sync: true);
  @override
  Future<void> initialize() async {
    if (offline) throw Exception('offline');
  }

  @override
  Future<bool> alreadyAllowed() async => allowed;
  @override
  Future<bool> allowNotifications() async {
    permissionRequests++;
    return allowed;
  }

  @override
  Future<String?> registrationToken() async {
    requests++;
    if (tokenFailures > 0) {
      tokenFailures--;
      throw tokenError;
    }
    return 'first';
  }

  @override
  Stream<String> get tokens => updates.stream;
  @override
  Stream<String> get messages => notices.stream;
}

void main() {
  late FakeGateway gateway;
  late PushProbe probe;
  setUp(() {
    gateway = FakeGateway();
    probe = PushProbe(gateway, () {}, (token) async {});
  });
  tearDown(() async {
    probe.dispose();
    await gateway.updates.close();
    await gateway.notices.close();
  });
  test('Solicita un token solo tras conceder permiso', () async {
    gateway.allowed = false;
    await probe.activate();
    expect(probe.status, ProbeStatus.denied);
    expect(gateway.requests, 0);
    gateway.allowed = true;
    await probe.activate();
    expect(probe.token, 'first');
  });
  test('Permite reintentar un fallo de conexión', () async {
    gateway.offline = true;
    await probe.activate();
    expect(probe.status, ProbeStatus.failed);
    gateway.offline = false;
    await probe.activate();
    expect(probe.status, ProbeStatus.ready);
  });
  test(
    'Evita activaciones duplicadas y recibe cambios de token y mensajes',
    () async {
      await Future.wait([probe.activate(), probe.activate()]);
      expect(gateway.requests, 1);
      gateway.updates.add('second');
      await Future<void>.delayed(Duration.zero);
      gateway.notices.add('Aviso de prueba');
      expect(probe.token, 'second');
      expect(probe.lastMessage, 'Aviso de prueba');
    },
  );
  test('Al salir deja de escuchar y limpia el contenido', () async {
    await probe.activate();
    probe.dispose();
    gateway.notices.add('Después de salir');
    expect(probe.token, isNull);
    expect(probe.lastMessage, isNull);
    expect(gateway.notices.hasListener, isFalse);
    expect(gateway.updates.hasListener, isFalse);
  });

  test('Listo exige confirmación del backend y permite reintentar', () async {
    var offline = true;
    probe.dispose();
    probe = PushProbe(gateway, () {}, (value) async {
      if (offline) throw Exception('sin conexión');
    });
    await probe.activate();
    expect(probe.status, ProbeStatus.failed);
    offline = false;
    await probe.activate(ask: false);
    expect(probe.status, ProbeStatus.ready);
  });

  test(
    'Rotaciones conservan el último token y revocan al perder permiso',
    () async {
      final calls = <String?>[];
      probe.dispose();
      probe = PushProbe(gateway, () {}, (value) async {
        calls.add(value);
      });
      await probe.activate(ask: false);
      gateway.updates.add('second');
      gateway.updates.add('third');
      await Future<void>.delayed(Duration.zero);
      gateway.allowed = false;
      await probe.activate(ask: false);
      expect(calls, ['first', 'third', null]);
      expect(probe.token, isNull);
    },
  );

  testWidgets('Recupera FCM con espera progresiva sin volver a pedir permiso', (
    tester,
  ) async {
    gateway.tokenFailures = 2;
    final calls = <String?>[];
    probe.dispose();
    probe = PushProbe(gateway, () {}, (value) async {
      calls.add(value);
    }, retryDelays: const [Duration(seconds: 5), Duration(seconds: 15)]);

    await probe.activate();
    expect(probe.status, ProbeStatus.retrying);
    expect(gateway.requests, 1);
    expect(probe.diagnostic?.code, 'AF-REGISTRO-TEMPORAL');
    expect(probe.retryAfterSeconds, 5);

    await tester.pump(const Duration(seconds: 4));
    expect(gateway.requests, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(gateway.requests, 2);
    expect(probe.status, ProbeStatus.retrying);

    await tester.pump(const Duration(seconds: 14));
    expect(gateway.requests, 2);
    await tester.pump(const Duration(seconds: 1));
    expect(gateway.requests, 3);
    expect(gateway.permissionRequests, 1);
    expect(probe.status, ProbeStatus.ready);
    expect(probe.diagnostic, isNull);
    expect(probe.retryAfterSeconds, isNull);
    expect(calls, ['first']);
    await tester.pump(const Duration(minutes: 2));
    expect(gateway.requests, 3);
  });

  testWidgets('Agota los reintentos sin mantener un bucle infinito', (
    tester,
  ) async {
    gateway.tokenFailures = 10;
    probe.dispose();
    probe = PushProbe(
      gateway,
      () {},
      (_) async {},
      retryDelays: const [Duration(seconds: 5), Duration(seconds: 15)],
    );

    await probe.activate();
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 15));
    expect(probe.status, ProbeStatus.failed);
    expect(gateway.requests, 3);
    await tester.pump(const Duration(minutes: 2));
    expect(gateway.requests, 3);
    expect(gateway.permissionRequests, 1);
  });

  testWidgets('Reintenta un fallo temporal al registrar en Laravel', (
    tester,
  ) async {
    var attempts = 0;
    probe.dispose();
    probe = PushProbe(gateway, () {}, (_) async {
      if (++attempts == 1) throw const ApiError('No disponible', 503);
    }, retryDelays: const [Duration(seconds: 5)]);

    await probe.activate();
    expect(probe.status, ProbeStatus.retrying);
    expect(probe.diagnostic?.code, 'AF-VINCULO-SERVICIO');
    await tester.pump(const Duration(seconds: 5));
    expect(attempts, 2);
    expect(probe.status, ProbeStatus.ready);
    expect(gateway.permissionRequests, 1);
  });

  testWidgets('No reintenta conflictos ni sesiones que requieren autenticar', (
    tester,
  ) async {
    for (final status in [401, 403, 409, 412]) {
      var attempts = 0;
      probe.dispose();
      probe = PushProbe(gateway, () {}, (_) async {
        attempts++;
        throw ApiError('No autorizado', status);
      }, retryDelays: const [Duration(seconds: 5)]);
      await probe.activate();
      expect(probe.status, ProbeStatus.failed);
      if (status == 412) {
        expect(probe.problem, contains('Cierra sesión'));
        expect(probe.diagnostic?.code, 'AF-VINCULO-ALTA');
        expect(probe.diagnostic?.offerRetry, isFalse);
      }
      await tester.pump(const Duration(minutes: 2));
      expect(attempts, 1);
    }
  });

  testWidgets('Cancela el reintento si el SDK entrega un token actualizado', (
    tester,
  ) async {
    gateway.tokenFailures = 1;
    final calls = <String?>[];
    probe.dispose();
    probe = PushProbe(gateway, () {}, (value) async {
      calls.add(value);
    }, retryDelays: const [Duration(seconds: 5)]);
    await probe.activate();
    expect(probe.status, ProbeStatus.retrying);
    gateway.updates.add('renewed');
    await tester.pump();
    expect(probe.status, ProbeStatus.ready);
    expect(calls, ['renewed']);
    await tester.pump(const Duration(minutes: 2));
    expect(gateway.requests, 1);
  });

  testWidgets('Cancela el temporizador al cerrar la pantalla', (tester) async {
    gateway.tokenFailures = 1;
    await probe.activate();
    expect(probe.status, ProbeStatus.retrying);
    probe.dispose();
    await tester.pump(const Duration(minutes: 2));
    expect(gateway.requests, 1);
  });

  testWidgets('Reintentar manualmente cancela el reintento pendiente', (
    tester,
  ) async {
    probe.dispose();

    // Crear la instancia dentro del entorno de tiempo simulado.
    probe = PushProbe(
      gateway,
      () {},
      (_) async {},
      retryDelays: const [Duration(seconds: 5)],
    );

    gateway.tokenFailures = 1;

    await probe.activate();
    expect(probe.status, ProbeStatus.retrying);

    await probe.activate();
    expect(probe.status, ProbeStatus.ready);

    await tester.pump(const Duration(minutes: 2));

    expect(gateway.requests, 2);
  });

  testWidgets('Respeta la revocación de permisos durante la espera', (
    tester,
  ) async {
    gateway.tokenFailures = 1;
    final calls = <String?>[];
    probe.dispose();
    probe = PushProbe(gateway, () {}, (value) async {
      calls.add(value);
    }, retryDelays: const [Duration(seconds: 5)]);
    await probe.activate();
    gateway.allowed = false;
    await tester.pump(const Duration(seconds: 5));
    expect(probe.status, ProbeStatus.idle);
    expect(gateway.requests, 1);
    expect(gateway.permissionRequests, 1);
    expect(calls, [null]);
  });
}
