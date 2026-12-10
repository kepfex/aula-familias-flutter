import '../../core/network/api_client.dart';
import 'student.dart';

class StudentService {
  final ApiClient api;
  StudentService(this.api);
  Future<List<Student>> students(String token) async {
    final response = await api.request('/guardian/students', token: token);
    final rows = response['data'];
    if (rows is! List) throw const ApiError('Se esperaba una lista en data.');
    try {
      return rows.map((row) {
        if (row is! Map<String, dynamic>) throw const FormatException();
        return Student.fromJson(row);
      }).toList();
    } on FormatException {
      throw const ApiError('Laravel devolvió un estudiante incompleto.');
    }
  }
}
