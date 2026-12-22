import 'package:material_ui/material_ui.dart';

import '../../core/ui/acp_theme.dart';
import 'family_data.dart';

class FamilyCharts extends StatelessWidget {
  final List<RowData> days;
  const FamilyCharts(this.days, {super.key});

  @override
  Widget build(BuildContext context) {
    final closed = days.where((day) => day['closed'] == true);
    final entries = days.expand((d) => rowsOf(d, 'marks'))
        .where((m) => m['event'] == 'Entrada');
    return Column(children: [
      _Bars('Jornadas cerradas', counts(closed), 'Aún no hay cierres este mes.'),
      _Bars('Puntualidad de entradas', counts(entries), 'Aún no hay entradas este mes.'),
    ]);
  }
}

class _Bars extends StatelessWidget {
  final String title;
  final Map<String, int> values;
  final String empty;
  const _Bars(this.title, this.values, this.empty);

  @override
  Widget build(BuildContext context) {
    final total = values.values.fold<int>(0, (sum, v) => sum + v);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(
            children: [
              AcpIconTile(title == 'Jornadas cerradas'
                ? Icons.fact_check_outlined : Icons.schedule_outlined),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            ],
          ),
          if (total == 0) ...[
            const SizedBox(height: 12),
            Text(empty, style: theme.textTheme.bodyMedium?.copyWith(color: acpMuted)),
          ],
          for (final item in values.entries) ...[
            const SizedBox(height: 12),
            Text('${item.key} · ${item.value} de $total'),
            const SizedBox(height: 5),
            LinearProgressIndicator(
              minHeight: 9,
              borderRadius: BorderRadius.circular(8),
              value: item.value / total,
              color: switch (item.key) {
                'Presente' || 'A tiempo' => const Color(0xff008573),
                'Ausente' => theme.colorScheme.error,
                'Tarde' || 'Asistencia parcial' => const Color(0xffbd6600),
                _ => theme.colorScheme.primary,
              },
            ),
          ],
        ]),
      ),
    );
  }
}
