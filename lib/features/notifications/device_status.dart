import 'package:material_ui/material_ui.dart';

import 'push_diagnostic.dart';
import 'push_probe.dart';

class DeviceStatus extends StatelessWidget {
  final PushProbe probe;
  const DeviceStatus(this.probe, {super.key});

  @override
  Widget build(BuildContext context) {
    final status = probe.status;
    final issue = probe.diagnostic;
    final theme = Theme.of(context);
    final title = switch (status) {
      ProbeStatus.idle => 'Activa las notificaciones',
      ProbeStatus.activating => 'Comprobando notificaciones',
      ProbeStatus.denied => 'Permiso de notificaciones pendiente',
      ProbeStatus.ready => 'Notificaciones vinculadas',
      ProbeStatus.retrying => 'Intentando recuperar la vinculación',
      ProbeStatus.failed => 'No se pudo comprobar la vinculación',
    };
    final icon = switch (status) {
      ProbeStatus.ready => Icons.check_circle_outline,
      ProbeStatus.denied || ProbeStatus.failed => Icons.error_outline,
      ProbeStatus.retrying => Icons.refresh,
      _ => Icons.notifications_outlined,
    };
    final label = switch (status) {
      ProbeStatus.idle => 'Activa los avisos de entrada y salida del colegio.',
      ProbeStatus.activating => 'Estamos verificando los permisos y el registro de este celular.',
      ProbeStatus.denied => 'Abre Ajustes de Android, busca Aula Familias y permite sus notificaciones. Después vuelve a comprobar.',
      ProbeStatus.ready => 'Este celular está vinculado a tu cuenta. Recuerda mantener Internet y las notificaciones activados.',
      ProbeStatus.retrying || ProbeStatus.failed =>
        issue?.message ?? 'No se pudo completar la comprobación. Reintenta.',
    };
    final showIssue =
        status == ProbeStatus.retrying || status == ProbeStatus.failed;
    final canRetry = status != ProbeStatus.ready &&
        status != ProbeStatus.activating &&
        (!showIssue || issue?.offerRetry != false);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(label),
            if (status == ProbeStatus.activating) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (showIssue && issue != null) ...[
              const SizedBox(height: 8),
              Text(issue.guidance),
              const SizedBox(height: 8),
              Text(
                'Código de soporte: ${issue.code}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (status == ProbeStatus.retrying &&
                probe.retryAfterSeconds != null) ...[
              const SizedBox(height: 8),
              Text('Reintento automático programado después de '
                  '${probe.retryAfterSeconds} segundos.'),
            ],
            if (canRetry)
              TextButton(
                onPressed: () => probe.activate(
                  ask: status == ProbeStatus.idle ||
                      status == ProbeStatus.denied ||
                      issue?.stage == PushStage.permission,
                ),
                child: Text(switch (status) {
                  ProbeStatus.idle => 'Activar notificaciones',
                  ProbeStatus.denied => 'Volver a comprobar',
                  _ => 'Reintentar ahora',
                }),
              ),
          ],
        ),
      ),
    );
  }
}
