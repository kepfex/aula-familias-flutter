import 'package:material_ui/material_ui.dart';

import '../../core/ui/acp_theme.dart';
import '../auth/session.dart';

class GuardianAccountCard extends StatelessWidget {
  final Session session;
  const GuardianAccountCard(this.session, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contact = session.contactEmail;
    final separateContact = contact != null &&
        contact.toLowerCase() != session.email.toLowerCase();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AcpIconTile(Icons.person_outline),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(session.fullName ?? 'Apoderado',
                        style: theme.textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text('Apoderado · ${session.code ?? "Sin código"}',
                        style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 14),
            _ContactLine(
              icon: Icons.mail_outline,
              label: 'Correo de acceso',
              value: session.email,
            ),
            const SizedBox(height: 12),
            _ContactLine(
              icon: Icons.phone_outlined,
              label: 'Teléfono de contacto',
              value: session.phone ?? 'No registrado',
            ),
            if (separateContact || contact == null) ...[
              const SizedBox(height: 12),
              _ContactLine(
                icon: Icons.alternate_email,
                label: 'Correo de contacto',
                value: contact ?? 'No registrado',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ContactLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _ContactLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: acpMuted, size: 20),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 2),
            Text(value, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    ],
  );
}
