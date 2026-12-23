import 'dart:convert';

import 'package:aula_familias/core/ui/acp_theme.dart';
import 'package:aula_familias/features/auth/session.dart';
import 'package:aula_familias/features/students/attendance_notice_card.dart';
import 'package:aula_familias/features/students/guardian_account_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

String token() {
  final content = base64Url.encode(utf8.encode(jsonEncode({'exp': 1893456000})));
  return 'header.$content.signature';
}

Map<String, dynamic> profile({bool withContact = true}) => {
  'email': 'apoderado@example.test',
  'available_profiles': [
    {'type': 'guardian', 'code': 'P2600001'},
  ],
  if (withContact)
    'guardian_profile': {
      'full_name': 'María Ejemplo Torres',
      'phone': '999000111',
      'contact_email': 'contacto@example.test',
    },
};

Widget shell(Widget child) => MaterialApp(
  theme: buildAcpTheme(),
  home: Scaffold(body: ListView(children: [child])),
);

void main() {
  test('La sesión acepta el contacto del propio apoderado', () {
    final session = Session.fromProfile(token(), profile());
    expect(session.email, 'apoderado@example.test');
    expect(session.code, 'P2600001');
    expect(session.fullName, 'María Ejemplo Torres');
    expect(session.phone, '999000111');
    expect(session.contactEmail, 'contacto@example.test');
  });

  test('Una respuesta anterior no impide iniciar sesión', () {
    final session = Session.fromProfile(token(), profile(withContact: false));
    expect(session.email, 'apoderado@example.test');
    expect(session.fullName, isNull);
    expect(session.phone, isNull);
    expect(session.contactEmail, isNull);
  });

  testWidgets('Mi cuenta identifica al apoderado y sus contactos',
      (tester) async {
    await tester.pumpWidget(shell(GuardianAccountCard(
      Session.fromProfile(token(), profile()),
    )));
    expect(find.text('María Ejemplo Torres'), findsOneWidget);
    expect(find.text('Apoderado · P2600001'), findsOneWidget);
    expect(find.text('apoderado@example.test'), findsOneWidget);
    expect(find.text('999000111'), findsOneWidget);
    expect(find.text('contacto@example.test'), findsOneWidget);
  });

  testWidgets('Un aviso muestra aula, salida y condición sin inferir el horario',
      (tester) async {
    var read = false;
    await tester.pumpWidget(shell(AttendanceNoticeCard({
      'student_name': 'Estudiante de prueba',
      'grade': 'Segundo grado',
      'section': 'B',
      'event': 'Salida',
      'status_label': 'Anticipado',
      'recorded_at': '2026-12-21 12:30:00',
      'read_at': null,
    }, onRead: () => read = true)));
    expect(find.text('Estudiante de prueba'), findsOneWidget);
    expect(find.text('Segundo grado · Sección B'), findsOneWidget);
    expect(find.text('Salida · 12:30'), findsOneWidget);
    expect(find.text('Anticipado'), findsOneWidget);
    expect(tester.widget<AcpPill>(find.byType(AcpPill)).tone, AcpTone.warning);
    await tester.tap(find.text('Marcar como leído'));
    expect(read, isTrue);
  });

  testWidgets('Un aviso antiguo conserva el nombre de la lista y el evento',
      (tester) async {
    await tester.pumpWidget(shell(const AttendanceNoticeCard({
      'event': 'Entrada',
      'recorded_at': '2026-12-21 08:00:00',
      'read_at': '2026-12-21 08:05:00',
    }, fallbackName: 'Estudiante vinculado')));
    expect(find.text('Estudiante vinculado'), findsOneWidget);
    expect(find.text('Aula no disponible'), findsOneWidget);
    expect(find.text('Entrada · 08:00'), findsOneWidget);
    expect(find.text('Leído'), findsOneWidget);
    expect(find.text('Marcar como leído'), findsNothing);
  });
}
