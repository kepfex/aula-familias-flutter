import 'dart:convert';

import '../../core/network/api_client.dart';

class Session {
  final String token;
  final DateTime expiresAt;
  final String email;
  final String? code;
  final String? fullName;
  final String? phone;
  final String? contactEmail;

  const Session(this.token, this.expiresAt, this.email, this.code, {
    this.fullName,
    this.phone,
    this.contactEmail,
  });

  static String? _optionalText(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim();
  }

  // Solo sirve para programar el refresco. Laravel valida la firma y el perfil.
  static DateTime expiration(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) throw const FormatException();
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is Map && payload['exp'] is int) {
        return DateTime.fromMillisecondsSinceEpoch(
          payload['exp'] * 1000,
          isUtc: true,
        );
      }
    } on FormatException {
      // Una credencial dañada exige un nuevo ingreso.
    } on RangeError {
      // Fecha inválida.
    }
    throw const ApiError('Sesión inválida. Vuelve a ingresar.', 401);
  }

  factory Session.fromProfile(String token, Map<String, dynamic> data) {
    final profiles = data['available_profiles'];
    if (profiles is! List) throw const ApiError('Falta la lista de perfiles.');
    for (final profile in profiles.whereType<Map<String, dynamic>>()) {
      if (profile['type'] == 'guardian') {
        final contact = data['guardian_profile'];
        final details = contact is Map<String, dynamic>
            ? contact : <String, dynamic>{};
        return Session(
          token,
          expiration(token),
          data['email']?.toString() ?? '',
          profile['code']?.toString(),
          fullName: _optionalText(details['full_name']),
          phone: _optionalText(details['phone']),
          contactEmail: _optionalText(details['contact_email']),
        );
      }
    }
    throw const ApiError('Necesitas un perfil de apoderado activo.', 403);
  }
}
