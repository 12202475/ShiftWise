import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';
import '../widgets/planner_widgets.dart';

class AssignmentsScreen extends StatelessWidget {
  const AssignmentsScreen({
    super.key,
    required this.assignments,
    required this.today,
    required this.onAdd,
    required this.onView,
  });

  final List<Assignment> assignments;
  final DateTime today;
  final VoidCallback onAdd;
  final ValueChanged<Assignment> onView;

  @override
  Widget build(BuildContext context) {
    final pending = assignments.where((assignment) => !assignment.completed);
    final completed = assignments.where((assignment) => assignment.completed);
    return PlannerPage(
      title: 'Assignments',
      subtitle: 'Upcoming deadlines',
      children: [
        PlannerButton(label: '+ Add assignment', onPressed: onAdd),
        ...section(context, 'Pending', pending, 'No pending assignments.'),
        ...section(
          context,
          'Completed',
          completed,
          'No completed assignments.',
        ),
      ],
    );
  }

  List<Widget> section(
    BuildContext context,
    String title,
    Iterable<Assignment> items,
    String emptyLabel,
  ) {
    final dates = MaterialLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      if (items.isEmpty) PlannerCard(emptyLabel),
      for (final assignment in items)
        PlannerCard(
          '${assignment.title} • ${dates.formatShortMonthDay(assignment.dueDate)}'
          ' • ${assignment.priority.label} • ${assignment.statusOn(today).label}',
          icon: assignment.completed
              ? Icons.task_alt
              : Icons.assignment_outlined,
          iconColor: assignment.statusOn(today) == AssignmentStatus.overdue
              ? colors.error
              : null,
          onTap: () => onView(assignment),
        ),
    ];
  }
}

class AssignmentDetails extends StatelessWidget {
  const AssignmentDetails({
    super.key,
    required this.assignment,
    required this.today,
    required this.onComplete,
    required this.onEdit,
    required this.onDelete,
    required this.onBack,
  });

  final Assignment assignment;
  final DateTime today;
  final VoidCallback onComplete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    return PlannerPage(
      title: 'Assignment details',
      subtitle: assignment.title,
      children: [
        if (assignment.subject.isNotEmpty)
          PlannerCard('Subject • ${assignment.subject}'),
        PlannerCard('Due date • ${dates.formatFullDate(assignment.dueDate)}'),
        PlannerCard('Priority • ${assignment.priority.label}'),
        PlannerCard('Status • ${assignment.statusOn(today).label}'),
        PlannerCard(
          assignment.notes.isEmpty
              ? 'No notes added.'
              : 'Notes\n${assignment.notes}',
        ),
        if (!assignment.completed)
          PlannerButton(label: 'Mark as completed', onPressed: onComplete),
        PlannerButton(label: 'Edit assignment', onPressed: onEdit),
        OutlinedButton(
          onPressed: onDelete,
          child: const Text('Delete assignment'),
        ),
        TextButton(onPressed: onBack, child: const Text('Back to assignments')),
      ],
    );
  }
}
