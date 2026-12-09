import 'package:material_ui/material_ui.dart';

import '../models/planner_activity.dart';
import '../widgets/planner_widgets.dart';

class CalendarScreen extends StatelessWidget {
  const CalendarScreen({
    super.key,
    required this.weekStart,
    required this.activities,
    required this.filter,
    required this.onWeekChanged,
    required this.onFilterChanged,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final DateTime weekStart;
  final List<PlannerActivity> activities;
  final ActivityType? filter;
  final ValueChanged<DateTime> onWeekChanged;
  final ValueChanged<ActivityType?> onFilterChanged;
  final VoidCallback onAdd;
  final ValueChanged<PlannerActivity> onEdit;
  final ValueChanged<PlannerActivity> onDelete;

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final weekEnd = DateUtils.addDaysToDate(weekStart, 7);
    final days = <DateTime, List<PlannerActivity>>{};
    for (final activity in activities) {
      if (activity.start.isBefore(weekStart) ||
          !activity.start.isBefore(weekEnd)) {
        continue;
      }
      if (filter != null && activity.type != filter) continue;
      days
          .putIfAbsent(DateUtils.dateOnly(activity.start), () => [])
          .add(activity);
    }

    return PlannerPage(
      title: 'Calendar',
      subtitle: 'Your work and study schedule',
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous week',
              onPressed: () =>
                  onWeekChanged(DateUtils.addDaysToDate(weekStart, -7)),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${dates.formatShortDate(weekStart)} – ${dates.formatShortDate(DateUtils.addDaysToDate(weekStart, 6))}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            IconButton(
              tooltip: 'Next week',
              onPressed: () => onWeekChanged(weekEnd),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (type, label) in [
              (null, 'All'),
              (ActivityType.university, 'Classes'),
              (ActivityType.work, 'Work shifts'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: filter == type,
                onSelected: (_) => onFilterChanged(type),
              ),
          ],
        ),
        PlannerButton(label: '+ Add activity', onPressed: onAdd),
        if (days.isEmpty)
          const PlannerCard('No matching activities this week.'),
        for (final day in days.entries) ...[
          Text(
            dates.formatFullDate(day.key),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final activity in day.value)
            _ActivityCard(
              activity: activity,
              onEdit: () => onEdit(activity),
              onDelete: () => onDelete(activity),
            ),
        ],
      ],
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.onEdit,
    required this.onDelete,
  });

  final PlannerActivity activity;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final work = activity.type == ActivityType.work;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = work
        ? (dark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E))
        : (dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8));
    final start = TimeOfDay.fromDateTime(activity.start).format(context);
    final end = TimeOfDay.fromDateTime(activity.end).format(context);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      child: ListTile(
        leading: Icon(
          work ? Icons.work_outline : Icons.school_outlined,
          color: accent,
        ),
        title: Text(
          activity.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(activity.type.label, style: TextStyle(color: accent)),
            Text('$start – $end'),
            Text(activity.location),
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Manage ${activity.title}',
          onSelected: (action) => action == 'edit' ? onEdit() : onDelete(),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Edit activity')),
            PopupMenuItem(value: 'delete', child: Text('Delete activity')),
          ],
        ),
      ),
    );
  }
}
