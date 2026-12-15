typedef RowData = Map<String, dynamic>;

DateTime limaToday([DateTime? now]) {
  final local = (now ?? DateTime.now()).toUtc().subtract(const Duration(hours: 5));
  return DateTime.utc(local.year, local.month, local.day);
}

String isoDay(DateTime d) => d.toIso8601String().substring(0, 10);
String shortDay(String date) => date.substring(0, 10).split('-').reversed.join('/');

enum Period {
  day('Día'), week('Semana'), month('Mes');
  const Period(this.label);
  final String label;

  DateTime move(DateTime date, int direction) => switch (this) {
    Period.day => date.add(Duration(days: direction)),
    Period.week => date.add(Duration(days: 1 - date.weekday + direction * 7)),
    Period.month => DateTime.utc(date.year, date.month + direction),
  };
}

List<RowData> rowsOf(RowData response, [String key = 'data']) =>
    (response[key] as List).cast<RowData>();

Map<String, int> counts(Iterable<RowData> rows) {
  final values = <String, int>{};
  for (final row in rows) {
    final label = row['label'] as String;
    values[label] = (values[label] ?? 0) + 1;
  }
  return values;
}
