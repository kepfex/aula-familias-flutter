import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import 'firebase_gateway.dart';
import 'push_probe.dart';

class PushTestCard extends StatefulWidget {
  const PushTestCard({super.key});

  @override
  State<PushTestCard> createState() => _PushTestCardState();
}

class _PushTestCardState extends State<PushTestCard> {
  late final PushProbe probe = PushProbe(FirebaseGateway(), () {
    if (mounted) setState(() {});
  });

  @override
  void dispose() {
    probe.dispose();
    super.dispose();
  }

  Future<void> copyToken() async {
    final value = probe.token;
    if (value == null) return;
    String result;
    try {
      await Clipboard.setData(ClipboardData(text: value));
      result = 'Token FCM copiado para la prueba.';
    } on Exception {
      result = 'No se pudo copiar. Inténtalo de nuevo.';
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = probe.status;
    final label = switch (status) {
      ProbeStatus.idle => 'Activa los avisos para probar este celular.',
      ProbeStatus.activating => 'Conectando con Firebase…',
      ProbeStatus.denied => 'Permite las notificaciones en Ajustes de Android y vuelve a intentarlo.',
      ProbeStatus.ready => 'Este celular está listo para la prueba.',
      ProbeStatus.failed =>
        'Revisa Internet, Google Play y la configuración de Firebase.',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Prueba de notificaciones',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(label),
            if (probe.lastMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Último aviso: ${probe.lastMessage}',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            if (status == ProbeStatus.ready)
              TextButton.icon(
                onPressed: copyToken,
                icon: const Icon(Icons.copy),
                label: const Text('Copiar token FCM'),
              )
            else
              TextButton(
                onPressed: status == ProbeStatus.activating
                    ? null
                    : probe.activate,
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
