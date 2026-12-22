import 'package:material_ui/material_ui.dart';

import '../../core/ui/acp_theme.dart';
import 'student.dart';

/// Un estudiante no necesita un desplegable; varios conservan el selector.
class StudentSelector extends StatelessWidget {
  final List<Student> students;
  final int? selected;
  final ValueChanged<int> onSelected;

  const StudentSelector({
    required this.students,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (students.isEmpty) return const SizedBox.shrink();
    final current = students.firstWhere(
      (student) => student.id == selected,
      orElse: () => students.first,
    );
    final multiple = students.length > 1;
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const AcpIconTile(Icons.school_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    multiple ? 'Selecciona un estudiante' : 'Estudiante vinculado',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: acpMuted,
                    ),
                  ),
                  if (multiple)
                    DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        key: const ValueKey('student-selector'),
                        isExpanded: true,
                        value: current.id,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                        style: theme.textTheme.titleMedium,
                        items: [
                          for (final student in students)
                            DropdownMenuItem(
                              value: student.id,
                              child: Text(
                                student.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (id) {
                          if (id != null && id != current.id) onSelected(id);
                        },
                      ),
                    )
                  else ...[
                    const SizedBox(height: 5),
                    Text(current.name, style: theme.textTheme.titleMedium),
                  ],
                  Text(
                    current.code,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
