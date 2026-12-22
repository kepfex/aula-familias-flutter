import 'package:material_ui/material_ui.dart';

import 'push_probe.dart';

class DeviceStatus extends StatelessWidget {
  final PushProbe probe;
  const DeviceStatus(this.probe, {super.key});

  @override
  Widget build(BuildContext context) {
    final status = probe.status;
    final label = switch (status) {
      ProbeStatus.idle => 'Activa los avisos para esta cuenta.',
      ProbeStatus.activating => 'Actualizando el registro del celular…',
      ProbeStatus.denied => 'Permite las notificaciones en Ajustes de Android y vuelve a intentarlo.',
      ProbeStatus.ready => 'Celular vinculado a tu cuenta.',
      ProbeStatus.retrying || ProbeStatus.failed =>
        probe.problem ?? 'Reintenta.',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              status == ProbeStatus.ready ? 'FCM · Vinculado' : 'FCM · Este celular',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(label),
            if (status != ProbeStatus.ready)
              TextButton(
                onPressed: status == ProbeStatus.activating
                    ? null
                    : () => probe.activate(),
                child: Text(
                  status == ProbeStatus.idle ? 'Activar avisos' : 'Reintentar',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
