import 'package:aula_familias/features/auth/session.dart';
import 'package:aula_familias/features/notifications/notification_intro.dart';
import 'package:aula_familias/features/notifications/push_probe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Session account(String code, {String email = 'test@example.org'}) =>
    Session('jwt', DateTime.utc(2027), email, code);

void main() {
  const production = 'https://api.example.org/api';
  late Map<String, String> saved;

  NotificationIntroPreference preference(
    Session session, {
    String server = production,
  }) => NotificationIntroPreference(
    key: NotificationIntroPreference.storageKey(server, session),
    read: (key) async => saved[key],
    write: (key, value) async { saved[key] = value; },
  );

  setUp(() => saved = {});

  test('La guía solo aparece cuando falta el permiso y se leyó la preferencia',
      () async {
    final intro = preference(account('P1'));
    expect(intro.shouldShow(ProbeStatus.idle), isFalse);
    await intro.load();
    for (final status in ProbeStatus.values) {
      expect(intro.shouldShow(status), status == ProbeStatus.idle);
    }
  });

  test('La decisión se conserva al volver a abrir la aplicación', () async {
    final intro = preference(account('P1'));
    await intro.load();
    final saving = intro.dismiss();
    expect(intro.shouldShow(ProbeStatus.idle), isFalse);
    await saving;

    final restarted = preference(account('P1', email: 'nuevo@example.org'));
    await restarted.load();
    expect(restarted.shouldShow(ProbeStatus.idle), isFalse);
    expect(saved.values.single, '1');
  });

  test('Otra cuenta y otro servidor mantienen preferencias independientes',
      () async {
    final intro = preference(account('P1'));
    await intro.load();
    await intro.dismiss();
    final other = preference(account('P2'));
    await other.load();
    expect(other.shouldShow(ProbeStatus.idle), isTrue);
    final development = preference(account('P1'), server: 'http://localhost/api');
    await development.load();
    expect(development.shouldShow(ProbeStatus.idle), isTrue);
  });

  test('Un error de almacenamiento no bloquea la guía ni su descarte', () async {
    final intro = NotificationIntroPreference(
      key: 'test',
      read: (_) async => throw Exception('no disponible'),
      write: (_, _) async => throw Exception('no disponible'),
    );
    await intro.load();
    expect(intro.shouldShow(ProbeStatus.idle), isTrue);
    await intro.dismiss();
    expect(intro.shouldShow(ProbeStatus.idle), isFalse);
  });

  testWidgets('Ahora no no solicita permisos de notificaciones', (tester) async {
    var activate = 0;
    var later = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NotificationIntroCard(
        onActivate: () => activate++,
        onLater: () => later++,
      )),
    ));
    await tester.tap(find.text('Ahora no'));
    expect(later, 1);
    expect(activate, 0);
  });

  testWidgets('Activar notificaciones invoca solo la acción de activación',
      (tester) async {
    var activate = 0;
    var later = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NotificationIntroCard(
        onActivate: () => activate++,
        onLater: () => later++,
      )),
    ));
    await tester.tap(find.text('Activar notificaciones'));
    expect(activate, 1);
    expect(later, 0);
  });
}
