import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import 'firebase_gateway.dart';
import 'push_probe.dart';

class PushTestCard extends StatefulWidget {
  final String accessToken;
  final ApiClient api;
  const PushTestCard({required this.accessToken, required this.api, super.key});

  @override
  State<PushTestCard> createState() => _PushTestCardState();
}

class _PushTestCardState extends State<PushTestCard>
    with WidgetsBindingObserver {
  late final PushProbe probe = PushProbe(
    FirebaseGateway(),
    () {
      if (mounted) setState(() {});
    },
    (value) async {
      await widget.api.request(
        '/guardian/push-device',
        token: widget.accessToken,
        method: value == null ? 'DELETE' : 'PUT',
        body: value == null ? null : {'fcm_token': value},
      );
    },
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    probe.activate(ask: false);
  }

  @override
  void didUpdateWidget(PushTestCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accessToken != widget.accessToken) probe.activate(ask: false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) probe.activate(ask: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
      ProbeStatus.idle => 'Activa los avisos para esta cuenta.',
      ProbeStatus.activating => 'Actualizando el registro del celular…',
      ProbeStatus.denied => 'Permite las notificaciones en Ajustes de Android y vuelve a intentarlo.',
      ProbeStatus.ready => 'Celular vinculado a tu cuenta.',
      ProbeStatus.failed => probe.problem ?? 'Reintenta.',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Notificaciones',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(label),
            if (kDebugMode && probe.lastMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Último aviso: ${probe.lastMessage}',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            if (status == ProbeStatus.ready && kDebugMode)
              TextButton.icon(
                onPressed: copyToken,
                icon: const Icon(Icons.copy),
                label: const Text('Copiar token FCM'),
              )
            else if (status != ProbeStatus.ready)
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
