import 'package:material_ui/material_ui.dart';

import '../../core/ui/acp_theme.dart';
import 'family_data.dart';

/// Respeta la hora y el evento enviados por Laravel; nunca calcula el horario.
class AttendanceNoticeCard extends StatelessWidget {
  final RowData notice;
  final String? fallbackName;
  final VoidCallback? onRead;
  const AttendanceNoticeCard(this.notice, {
    this.fallbackName,
    this.onRead,
    super.key,
  });

  String? _text(String key) {
    final value = notice[key];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fresh = notice['read_at'] == null;
    final event = _text('event') ?? 'Marcación';
    final stamp = _text('recorded_at') ?? '';
    final time = stamp.length >= 16 ? stamp.substring(11, 16) : 'No disponible';
    final state = _text('status_label');
    final grade = _text('grade');
    final section = _text('section');
    final classroom = [
      if (grade != null) grade,
      if (section != null) 'Sección $section',
    ].join(' · ');
    final eventTone = event == 'Entrada' ? AcpTone.info : AcpTone.neutral;
    return Card(
      color: fresh ? acpTint : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: fresh ? AcpTone.info.border : acpBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: fresh ? onRead : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AcpIconTile(
                event == 'Entrada' ? Icons.login
                    : event == 'Salida' ? Icons.logout : Icons.event_note,
                tone: eventTone,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_text('student_name') ?? fallbackName ?? 'Estudiante',
                      style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(classroom.isEmpty ? 'Aula no disponible' : classroom,
                      style: theme.textTheme.bodySmall),
                    const SizedBox(height: 10),
                    Text('$event · $time',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      )),
                    if (state != null) ...[
                      const SizedBox(height: 6),
                      AcpPill(state, tone: AcpTone.attendance(state)),
                    ],
                    const SizedBox(height: 8),
                    Text(fresh ? 'Marcar como leído' : 'Leído',
                      style: TextStyle(
                        color: fresh ? acpBlue : acpMuted,
                        fontWeight: fresh ? FontWeight.w700 : FontWeight.w400,
                      )),
                  ],
                ),
              ),
              if (fresh)
                const Icon(Icons.mark_email_unread_outlined,
                    color: acpBlue, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
