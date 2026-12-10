# Aula Familias

Aplicación Android para apoderados. Consulta los estudiantes vinculados a la cuenta autenticada en Laravel. El identificador Android es `pe.devfex.aula_familias`.

## Desarrollo

Usa Flutter 3.50 o posterior con Dart 3.14 o superior, Android SDK y un dispositivo autorizado. Ejecuta `flutter pub get`, `flutter analyze` y `flutter test`. Conserva `pubspec.lock` en Git.

En el backend local ejecuta `php artisan serve --host=127.0.0.1 --port=8000`. Con el dispositivo conectado usa `adb reverse tcp:8000 tcp:8000` y después `flutter run`. En Git Bash para Windows puedes ejecutar ADB mediante `"$LOCALAPPDATA/Android/sdk/platform-tools/adb.exe"` si está fuera del PATH.

La URL predeterminada es `http://127.0.0.1:8000/api` para desarrollo USB. Para otro entorno usa `flutter run --dart-define=API_URL=https://api.example.org/api` con la URL real sin barra final. Cada servidor tiene su propia clave de almacenamiento.

## Sesión

El login usa correo y contraseña. La app valida el perfil guardian en GET /auth/me y guarda únicamente el JWT en el almacenamiento seguro. Al abrir, valida el JWT guardado. La vista consulta GET /guardian/students sin enviar un ID de apoderado. La renovación usa POST /auth/refresh mientras el JWT sigue vigente. Si el servidor rechaza el acceso se elimina la sesión. Una falla temporal de conexión durante la restauración permite reintentar. Al salir se elimina la copia local y se solicita POST /auth/logout.

## Prueba manual

1. Ingresa con una cuenta de prueba, verifica la lista, cierra la app desde recientes y vuelve a abrirla antes de vencer el JWT. Debe aparecer la misma familia.
2. Detén Laravel y abre la app. Reanuda el servidor y pulsa Reintentar. Debe recuperarse la sesión si sigue vigente.
3. Cierra sesión, reinicia y comprueba que se muestre el login. Inicia con otra cuenta y verifica el aislamiento.
4. Deja vencer un JWT con la app cerrada. Al abrir y recibir 401 se debe solicitar acceso nuevamente.
5. Con la app activa comprueba en Laravel el POST de renovación antes del vencimiento, seguido de la consulta del perfil y el listado.

Las pruebas automatizadas simulan HTTP y el almacenamiento. Valida el almacenamiento nativo y la comunicación con el servidor en Android.
