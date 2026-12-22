import 'package:aula_familias/core/network/api_client.dart';
import 'package:aula_familias/core/storage/token_store.dart';
import 'package:aula_familias/core/ui/acp_theme.dart';
import 'package:aula_familias/features/auth/auth_service.dart';
import 'package:aula_familias/features/auth/login_screen.dart';
import 'package:aula_familias/features/notifications/device_status.dart';
import 'package:aula_familias/features/notifications/push_probe.dart';
import 'package:aula_familias/features/students/student.dart';
import 'package:aula_familias/features/students/student_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryStore implements TokenStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

void main() {
  const one = Student(1, 'A000001', 'Estudiante uno');
  const two = Student(2, 'A000002', 'Estudiante dos');

  Widget shell(Widget child) => MaterialApp(
    theme: buildAcpTheme(),
    home: Scaffold(body: child),
  );

  testWidgets('Un solo estudiante se presenta sin desplegable', (tester) async {
    await tester.pumpWidget(shell(StudentSelector(
      students: const [one],
      selected: one.id,
      onSelected: (_) => fail('No debe seleccionar otro estudiante'),
    )));
    expect(find.text('Estudiante vinculado'), findsOneWidget);
    expect(find.text(one.name), findsOneWidget);
    expect(find.text(one.code), findsOneWidget);
    expect(find.byType(DropdownButton<int>), findsNothing);
  });

  testWidgets('Varios estudiantes permiten seleccionar la consulta', (tester) async {
    var selected = one.id;
    await tester.pumpWidget(shell(StatefulBuilder(
      builder: (context, setState) => StudentSelector(
        students: const [one, two],
        selected: selected,
        onSelected: (id) => setState(() => selected = id),
      ),
    )));
    expect(find.text('Selecciona un estudiante'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('student-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(two.name).last);
    await tester.pumpAndSettle();
    expect(selected, two.id);
    expect(find.text(two.code), findsOneWidget);
  });

  test('Los estados FCM tienen colores semánticos', () {
    expect(DeviceStatus.toneFor(ProbeStatus.ready), AcpTone.success);
    expect(DeviceStatus.toneFor(ProbeStatus.activating), AcpTone.info);
    expect(DeviceStatus.toneFor(ProbeStatus.retrying), AcpTone.warning);
    expect(DeviceStatus.toneFor(ProbeStatus.denied), AcpTone.warning);
    expect(DeviceStatus.toneFor(ProbeStatus.failed), AcpTone.error);
    expect(DeviceStatus.toneFor(ProbeStatus.idle), AcpTone.neutral);
  });

  testWidgets('Login institucional conserva la validación y oculta la clave',
      (tester) async {
    final client = MockClient((_) async =>
      throw StateError('El formulario vacío no debe hacer una solicitud'));
    addTearDown(client.close);
    final auth = AuthService(ApiClient(client), _MemoryStore());
    await tester.pumpWidget(MaterialApp(
      theme: buildAcpTheme(),
      home: LoginScreen(auth, null, (_) => fail('No debe iniciar sesión')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Aula Familias ACP'), findsOneWidget);
    expect(find.text('Acceso de apoderados'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    final password = find.byType(TextField).last;
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    final reveal = find.byTooltip('Mostrar contraseña');
    await tester.ensureVisible(reveal);
    await tester.tap(reveal);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(password).obscureText, isFalse);
    await tester.tap(find.byTooltip('Ocultar contraseña'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    final submit = find.text('Ingresar');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Ingresa tu correo y contraseña.'), findsOneWidget);
  });
}
