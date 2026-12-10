# Aula Familias

Aplicación Android para apoderados. Consulta los estudiantes vinculados a la cuenta autenticada en Laravel. El identificador Android es `pe.devfex.aula_familias`.

## Desarrollo

Usa Flutter 3.50 o posterior con Dart 3.14 o superior, Android SDK y un dispositivo autorizado. Ejecuta `flutter pub get`, `flutter analyze` y `flutter test`. Conserva `pubspec.lock` en Git.

En el backend local ejecuta `php artisan serve --host=127.0.0.1 --port=8000`. Con el dispositivo conectado usa `adb reverse tcp:8000 tcp:8000` y después `flutter run`. En Git Bash para Windows puedes ejecutar ADB mediante `"$LOCALAPPDATA/Android/sdk/platform-tools/adb.exe"` si está fuera del PATH.

La URL predeterminada es `http://127.0.0.1:8000/api` para desarrollo USB. Para otro entorno usa `flutter run --dart-define=API_URL=https://api.example.org/api` con la URL real sin barra final. Cada servidor tiene su propia clave de almacenamiento.

## Sesión móvil

POST /mobile/auth/login recibe correo y contraseña y devuelve un JWT y una credencial de renovación. La app guarda el par con flutter_secure_storage. Al reabrir, GET /auth/me valida el perfil. Un 401 permite un intento de POST /mobile/auth/refresh con la credencial de renovación. El servidor rota ambas credenciales y mantiene la fecha límite original. GET /guardian/students obtiene la lista de la familia autenticada.

Cada inicio crea una sesión. POST /mobile/auth/logout revoca la sesión correspondiente. Si falta conectividad se elimina la copia local y la pantalla advierte que el cierre remoto quedó sin confirmar. Volver a usar una credencial ya intercambiada revoca esa sesión. Si se pierde la respuesta después de la rotación, puede ser necesario iniciar sesión de nuevo.

## Prueba manual

1. Cierra la sesión de M5 y entra una vez con M5.1. Los JWT anteriores siguen funcionando hasta vencer.
2. Cierra la app y deja vencer el JWT. Con el servidor y el túnel USB activos, abre de nuevo. Debe recuperarse la familia sin ingresar la contraseña mientras la sesión móvil siga vigente.
3. Detén Laravel y abre la app. Reanuda el servidor y pulsa Reintentar.
4. Cierra sesión y abre de nuevo. Comprueba que se muestre el login y que otra cuenta vea únicamente sus estudiantes.
