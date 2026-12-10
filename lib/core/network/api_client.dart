import 'dart:developer' as developer;
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class ApiError implements Exception {
  final String message;
  final int? status;
  const ApiError(this.message, [this.status]);
}

class ApiClient {
  final http.Client client;
  ApiClient(this.client);

  Future<Map<String, dynamic>> request(
    String path, {
    String? token,
    String? method,
    Map<String, String>? body,
  }) async {
    final headers = {
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
    };
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    try {
      final request = switch (method ?? (body == null ? 'GET' : 'POST')) {
        'GET' => client.get(uri, headers: headers),
        'POST' => client.post(uri, headers: headers, body: jsonEncode(body)),
        'PUT' => client.put(uri, headers: headers, body: jsonEncode(body)),
        'DELETE' => client.delete(uri, headers: headers),
        _ => throw ArgumentError('Método HTTP inválido'),
      };
      final response = await request.timeout(ApiConfig.timeout);
      final status = response.statusCode;
      if (status == 401) {
        throw ApiError(
          path.endsWith('/login')
              ? 'Revisa el correo, la contraseña y el estado de la cuenta.'
              : 'Tu sesión venció. Vuelve a ingresar.',
          status,
        );
      }
      if (status == 403) {
        throw ApiError('El acceso de apoderado está deshabilitado.', status);
      }
      if (status == 422) {
        throw ApiError('Revisa el formato del correo.', status);
      }
      if (status < 200 || status >= 300) {
        throw ApiError('Error HTTP $status en $path.', status);
      }
      if (path.endsWith('/logout')) return {};
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is Map<String, dynamic>) return json;
      throw const FormatException();
    } on FormatException {
      throw ApiError('Formato inesperado en $path.');
    } on TimeoutException {
      throw ApiError('Se agotó el tiempo de espera en $path.');
    } on http.ClientException catch (e) {
      assert(() {
        developer.log('Conexión en $path: ${e.message}');
        return true;
      }());
      throw ApiError(
        'Falló la conexión en $path. Revisa Laravel y adb reverse.',
      );
    }
  }
}
