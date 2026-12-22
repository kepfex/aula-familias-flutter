# Aula Familias

Aplicación Android para apoderados. Consulta los estudiantes vinculados a la cuenta autenticada en Laravel. La variante de producción usa el identificador Android `pe.devfex.aula_familias`. Desarrollo usa `pe.devfex.aula_familias.dev` y se instala por separado.

## Desarrollo

Usa Flutter 3.50 o posterior con Dart 3.14 o superior, Android SDK y un dispositivo autorizado. Ejecuta `flutter pub get`, `flutter analyze` y `flutter test`. Conserva `pubspec.lock` en Git.

En el backend local ejecuta `php artisan serve --host=127.0.0.1 --port=8000`. Con el dispositivo conectado usa `adb reverse tcp:8000 tcp:8000` y después `flutter run --flavor dev`. En Git Bash para Windows puedes ejecutar ADB mediante `"$LOCALAPPDATA/Android/sdk/platform-tools/adb.exe"` si está fuera del PATH.

La variante `dev` usa `http://127.0.0.1:8000/api` para desarrollo USB. Si necesitas otro backend de desarrollo, usa `flutter run --flavor dev --dart-define=API_URL=https://api.example.org/api` con su URL sin barra final. La variante `prod` usa exclusivamente `https://api.aureliocardenas.space/api`. Cada servidor tiene su propia clave de almacenamiento.

## Configuración Android por entorno

Registra cada paquete en el proyecto Firebase correspondiente y descarga su archivo de configuración:

| Variante | Proyecto Firebase | Paquete Android | Ruta local del JSON |
| --- | --- | --- | --- |
| dev | aula-familias-dev | pe.devfex.aula_familias.dev | android/app/src/dev/google-services.json |
| prod | aula-familias-acp-prod | pe.devfex.aula_familias | android/app/src/prod/google-services.json |

No dejes un `google-services.json` global en la raíz de `android/app`: Gradle selecciona el JSON por variante. La app verifica el proyecto antes de solicitar tokens. No se requiere `lib/firebase_options.dart` para Android. Los archivos de configuración local no se versionan; las claves de servicio privadas se mantienen exclusivamente en el backend, nunca en la aplicación.

- Desarrollo: `flutter run --flavor dev`.
- Prueba de producción: `flutter build apk --debug --flavor prod`.
- Distribución: el APK release requerirá la firma de producción (no distribuir un APK firmado con claves de debug).

El backend de cada entorno debe usar credenciales del mismo proyecto Firebase. No iniciar sesión desde la variante de producción contra el servidor institucional hasta coordinar el cambio de sus credenciales FCM.

## Sesión móvil

POST /mobile/auth/login recibe correo y contraseña y devuelve un JWT y una credencial de renovación. La app guarda el par con flutter_secure_storage. Al reabrir, GET /auth/me valida el perfil. Un 401 permite un intento de POST /mobile/auth/refresh con la credencial de renovación. El servidor rota ambas credenciales y mantiene la fecha límite original. GET /guardian/students obtiene la lista de la familia autenticada.

Cada inicio crea una sesión. POST /mobile/auth/logout revoca la sesión correspondiente. Si falta conectividad se elimina la copia local y la pantalla advierte que el cierre remoto quedó sin confirmar. Volver a usar una credencial ya intercambiada revoca esa sesión. Si se pierde la respuesta después de la rotación, puede ser necesario iniciar sesión de nuevo.

## Prueba manual

1. Cierra la sesión de M5 y entra una vez con M5.1. Los JWT anteriores siguen funcionando hasta vencer.
2. Cierra la app y deja vencer el JWT. Con el servidor y el túnel USB activos, abre de nuevo. Debe recuperarse la familia sin ingresar la contraseña mientras la sesión móvil siga vigente.
3. Detén Laravel y abre la app. Reanuda el servidor y pulsa Reintentar.
4. Cierra sesión y abre de nuevo. Comprueba que se muestre el login y que otra cuenta vea únicamente sus estudiantes.

## Notificaciones de prueba en Android (M6)

En un clon nuevo, coloca los archivos JSON locales de las variantes según la tabla anterior. Ejecuta `flutter pub get` antes de compilar. No regeneres una configuración global con FlutterFire CLI.

En modo debug, inicia sesión, abre Mis estudiantes y pulsa Activar avisos. Copia el token FCM en el envío de prueba de Firebase Console. Envía un mensaje genérico con la app en segundo plano y otro con ella abierta. El primero aparece en la bandeja de Android y el segundo en la tarjeta de la sesión activa.

La consola dirige los mensajes a una instalación. Para esta fase usa solo contenido ficticio. Salir de la cuenta descarta los datos y escuchas de la tarjeta, pero Android aún puede presentar mensajes de prueba enviados a ese token. La vinculación de la instalación con una sesión en Laravel corresponde a M7.
