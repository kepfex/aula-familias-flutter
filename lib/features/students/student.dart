class Student {
  final int id;
  final String code;
  final String name;

  const Student(this.id, this.code, this.name);

  factory Student.fromJson(Map<String, dynamic> row) {
    final id = row['id'];
    final code = row['student_code'];
    final names =
        [row['first_names'], row['paternal_surname'], row['maternal_surname']]
            .whereType<String>()
            .map((part) => part.trim())
            .where((part) => part.isNotEmpty);
    if (id is! int || code is! String || names.isEmpty) {
      throw const FormatException('Estudiante incompleto');
    }
    return Student(id, code, names.join(' '));
  }
}
