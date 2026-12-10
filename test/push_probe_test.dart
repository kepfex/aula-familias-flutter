import 'dart:async';

import 'package:aula_familias/features/notifications/push_probe.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeGateway implements PushGateway {
  bool allowed = true;
  bool offline = false;
  int requests = 0;
  final updates = StreamController<String>.broadcast(sync: true);
  final notices = StreamController<String>.broadcast(sync: true);
  @override
  Future<void> initialize() async {
    if (offline) throw Exception('offline');
  }

  @override
  Future<bool> alreadyAllowed() async => allowed;
  @override
  Future<bool> allowNotifications() async => allowed;
  @override
  Future<String?> registrationToken() async {
    requests++;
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
}
