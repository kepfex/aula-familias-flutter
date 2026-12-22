import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/api_config.dart';
import '../auth/session.dart';
import 'push_probe.dart';

/// Guarda únicamente la decisión de haber visto la guía, no permisos ni tokens.
class NotificationIntroPreference {
  final String key;
  final Future<String?> Function(String key) read;
  final Future<void> Function(String key, String value) write;
  bool _loaded = false;
  bool _seen = false;

  NotificationIntroPreference({
    required this.key,
    required this.read,
    required this.write,
  });

  factory NotificationIntroPreference.forSession(Session session) {
    const storage = FlutterSecureStorage();
    return NotificationIntroPreference(
      key: storageKey(ApiConfig.baseUrl, session),
      read: (key) => storage.read(key: key),
      write: (key, value) => storage.write(key: key, value: value),
    );
  }

  static String storageKey(String baseUrl, Session session) {
    final code = session.code?.trim();
    final account = code != null && code.isNotEmpty
        ? 'code:${code.toUpperCase()}'
        : 'email:${session.email.trim().toLowerCase()}';
    return 'notifications.intro.v1.${Uri.encodeComponent(baseUrl)}.'
        '${Uri.encodeComponent(account)}';
  }

  bool shouldShow(ProbeStatus status) =>
      _loaded && !_seen && status == ProbeStatus.idle;

  Future<void> load() async {
    if (_loaded) return;
    try {
      _seen = await read(key) == '1';
    } on Exception {
      // La guía es opcional: un problema de almacenamiento no bloquea el acceso.
    } finally {
      _loaded = true;
    }
  }

  Future<void> dismiss() async {
    if (_seen) return;
    _seen = true;
    try {
      await write(key, '1');
    } on Exception {
      // Al menos se respeta la decisión durante esta sesión de la aplicación.
    }
  }
}

class NotificationIntroCard extends StatelessWidget {
  final VoidCallback onActivate;
  final VoidCallback onLater;

  const NotificationIntroCard({
    required this.onActivate,
    required this.onLater,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Icon(
                Icons.notifications_outlined,
                size: 32,
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Recibe avisos de asistencia',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Entérate cuando tus estudiantes ingresen o salgan del colegio, '
              'aunque no estés usando la aplicación.',
              style: TextStyle(color: theme.colorScheme.onSecondaryContainer),
            ),
            const SizedBox(height: 8),
            Text(
              'Si prefieres esperar, puedes activarlos después desde Mi cuenta.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onActivate,
              child: const Text('Activar notificaciones'),
            ),
            TextButton(
              onPressed: onLater,
              child: const Text('Ahora no'),
            ),
          ],
        ),
      ),
    );
  }
}
