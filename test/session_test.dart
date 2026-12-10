import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:aula_familias/core/network/api_client.dart';
import 'package:aula_familias/core/storage/token_store.dart';
import 'package:aula_familias/features/auth/auth_service.dart';
import 'package:aula_familias/features/students/student_service.dart';

class MemoryStore implements TokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String token) async {
    value = token;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

String token(int seconds) {
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + seconds;
  final payload = base64Url.encode(utf8.encode(jsonEncode({'exp': exp})));
  return 'test.$payload.signature';
}

void main() {
  late AuthService auth;
  late MemoryStore storage;
  late String first;
  late String next;
  int status = 200;
  bool guardian = true;
  int refreshCount = 0;
  int logoutCount = 0;
  setUp(() {
    status = 200;
    guardian = true;
    refreshCount = 0;
    logoutCount = 0;
    storage = MemoryStore();
    first = token(60);
    next = token(3600);
    auth = AuthService(
      ApiClient(
        MockClient((req) async {
          Response json(Object value) =>
              Response.bytes(utf8.encode(jsonEncode(value)), 200);
          Response pair(String access, String refresh) => json({
            'token': access,
            'refresh_token': refresh,
            'email': 'a@example.org',
            'available_profiles': [
              if (guardian) {'type': 'guardian', 'code': 'P1'},
            ],
          });
          if (req.url.path == '/api/mobile/auth/login') {
            expect(req.method, 'POST');
            return pair(first, 'secret1');
          }
          expect(
            req.headers['Authorization'],
            anyOf(
              'Bearer $first',
              'Bearer $next',
              'Bearer secret1',
              'Bearer secret2',
            ),
          );
          switch (req.url.path) {
            case '/api/auth/me':
              if (status != 200) return Response('', status);
              return json({
                'email': 'test@example.org',
                'available_profiles': [
                  if (guardian) {'type': 'guardian', 'code': 'P1'},
                ],
              });
            case '/api/mobile/auth/refresh':
              expect(req.headers['Authorization'], 'Bearer secret1');
              expect(req.method, 'POST');
              refreshCount++;
              return pair(next, 'secret2');
            case '/api/mobile/auth/logout':
              if (status == 503) return Response('', 503);
              logoutCount++;
              return Response('{}', 200);
            case '/api/guardian/students':
              expect(req.url.query, isEmpty);
              expect(req.headers['Authorization'], 'Bearer $next');
              return json({
                'data': [
                  {
                    'id': 1,
                    'first_names': 'María',
                    'paternal_surname': 'Peña',
                    'student_code': 'A1',
                  },
                ],
              });
            default:
              throw StateError('Ruta inesperada');
          }
        }),
      ),
      storage,
    );
  });

  test('Un equipo nuevo comienza sin sesión', () async {
    expect(await auth.restore(), isNull);
  });
  test('Restaura, renueva una vez, consulta estudiantes y cierra', () async {
    await auth.login('test@example.org', 'example');
    expect(jsonDecode(storage.value!)['token'], first);
    final session = (await auth.restore())!;
    final renewed = await auth.renewIfNeeded(session);
    expect(renewed.code, 'P1');
    expect(jsonDecode(storage.value!)['refresh_token'], 'secret2');
    await auth.renewIfNeeded(renewed);
    expect(refreshCount, 1);
    final rows = await StudentService(auth.api).students(renewed.token);
    expect(rows.single.name, 'María Peña');
    expect(await auth.logout(renewed), isTrue);
    expect(logoutCount, 1);
    expect(storage.value, isNull);
  });
  for (final code in [401, 403, 500]) {
    test(
      'Al restaurar con HTTP $code se respeta el estado de sesión',
      () async {
        storage.value = first;
        status = code;
        await expectLater(auth.restore(), throwsA(isA<ApiError>()));
        expect(storage.value, code == 500 ? first : isNull);
      },
    );
  }
  test('Rechaza una cuenta sin perfil activo y revoca el JWT', () async {
    guardian = false;
    await expectLater(
      auth.login('test@example.org', 'example'),
      throwsA(isA<ApiError>()),
    );
    expect(storage.value, isNull);
    expect(logoutCount, 1);
  });

  test(
    'Un JWT vencido al abrir usa la credencial móvil y guarda el nuevo par',
    () async {
      await auth.login('test@example.org', 'password');
      status = 401;
      expect((await auth.restore())!.token, next);
      expect(refreshCount, 1);
      expect(jsonDecode(storage.value!)['refresh_token'], 'secret2');
    },
  );

  test('Dos renovaciones simultáneas comparten un intercambio', () async {
    final session = await auth.login('test@example.org', 'password');
    final results = await Future.wait([
      auth.renewIfNeeded(session),
      auth.renewIfNeeded(session),
    ]);
    expect(results.map((value) => value.token), [next, next]);
    expect(refreshCount, 1);
  });

  test('Un fallo temporal conserva el par móvil', () async {
    await auth.login('test@example.org', 'password');
    status = 500;
    await expectLater(auth.restore(), throwsA(isA<ApiError>()));
    expect(jsonDecode(storage.value!)['refresh_token'], 'secret1');
    expect(refreshCount, 0);
  });

  test(
    'Al salir sin red guarda solo la baja y la reintenta al abrir',
    () async {
      final current = await auth.login('test@example.org', 'password');
      status = 503;
      expect(await auth.logout(current), false);
      expect(jsonDecode(storage.value!), {'pending_logout': 'secret1'});
      expect(await auth.restore(), isNull);
      expect(storage.value, isNotNull);
      status = 200;
      expect(await auth.restore(), isNull);
      expect(storage.value, isNull);
    },
  );
}
