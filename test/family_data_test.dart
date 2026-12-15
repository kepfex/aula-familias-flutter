import 'package:aula_familias/features/students/family_charts.dart';
import 'package:aula_familias/features/students/family_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Cambia de día según la hora del colegio', () {
    expect(isoDay(limaToday(DateTime.utc(2027, 1, 1, 4, 59))), '2026-12-31');
    expect(isoDay(limaToday(DateTime.utc(2027, 1, 1, 5))), '2027-01-01');
  });

  test('Navega por meses, semanas y años bisiestos', () {
    expect(Period.month.move(DateTime.utc(2026, 1, 31), 1), DateTime.utc(2026, 2));
    expect(Period.week.move(DateTime.utc(2026, 12, 13), 1), DateTime.utc(2026, 12, 14));
    expect(Period.day.move(DateTime.utc(2024, 3), -1), DateTime.utc(2024, 2, 29));
    expect(shortDay('2026-12-15 08:30:20'), '15/12/2026');
  });

  testWidgets('Separa entradas de salidas y excluye jornadas abiertas del cierre', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: FamilyCharts([
      {'closed': true, 'label': 'Presente', 'marks': <RowData>[
        {'event': 'Entrada', 'label': 'A tiempo'},
        {'event': 'Salida', 'label': 'Tarde'},
      ]},
      {'closed': false, 'label': 'Pendiente', 'marks': <RowData>[
        {'event': 'Entrada', 'label': 'Tarde'},
      ]},
    ]))));
    expect(find.text('Presente · 1 de 1'), findsOneWidget);
    expect(find.text('Tarde · 1 de 2'), findsOneWidget);
    expect(find.text('A tiempo · 1 de 2'), findsOneWidget);
    expect(find.textContaining('Pendiente'), findsNothing);
  });
}
