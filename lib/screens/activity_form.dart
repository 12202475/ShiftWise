import 'package:material_ui/material_ui.dart';

import '../models/planner_activity.dart';
import '../widgets/planner_widgets.dart';

class ActivityForm extends StatefulWidget {
  const ActivityForm({
    super.key,
    required this.activities,
    required this.initialDate,
    this.existingActivity,
    required this.onSave,
  });

  final List<PlannerActivity> activities;
  final DateTime initialDate;
  final PlannerActivity? existingActivity;
  final ValueChanged<PlannerActivity> onSave;

  @override
  State<ActivityForm> createState() => _ActivityFormState();
}

class _ActivityFormState extends State<ActivityForm> {
  final formKey = GlobalKey<FormState>();
  late final titleController = TextEditingController(text: existing?.title);
  late final locationController = TextEditingController(
    text: existing?.location,
  );
  late ActivityType type = existing?.type ?? ActivityType.university;
  late DateTime date = existing?.start ?? widget.initialDate;
  late TimeOfDay start = existing == null
      ? const TimeOfDay(hour: 9, minute: 0)
      : TimeOfDay.fromDateTime(existing!.start);
  late TimeOfDay end = existing == null
      ? const TimeOfDay(hour: 10, minute: 0)
      : TimeOfDay.fromDateTime(existing!.end);
  String? status;

  PlannerActivity? get existing => widget.existingActivity;

  @override
  void dispose() {
    titleController.dispose();
    locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    return Form(
      key: formKey,
      child: PlannerPage(
        title: existing == null ? 'Add activity' : 'Edit activity',
        subtitle: 'Plan a class or work shift',
        children: [
          DropdownButtonFormField<ActivityType>(
            initialValue: type,
            decoration: const InputDecoration(labelText: 'Activity type'),
            items: [
              for (final type in ActivityType.values)
                DropdownMenuItem(value: type, child: Text(type.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => type = value);
            },
          ),
          TextFormField(
            controller: titleController,
            decoration: const InputDecoration(labelText: 'Title'),
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Enter a title' : null,
          ),
          OutlinedButton.icon(
            onPressed: chooseDate,
            icon: const Icon(Icons.today_outlined),
            label: Text('Date • ${dates.formatMediumDate(date)}'),
          ),
          OutlinedButton.icon(
            onPressed: () => chooseTime(isStart: true),
            icon: const Icon(Icons.schedule),
            label: Text('Start time • ${start.format(context)}'),
          ),
          OutlinedButton.icon(
            onPressed: () => chooseTime(isStart: false),
            icon: const Icon(Icons.schedule),
            label: Text('End time • ${end.format(context)}'),
          ),
          TextFormField(
            controller: locationController,
            decoration: const InputDecoration(labelText: 'Location'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter a location'
                : null,
          ),
          if (status != null) Semantics(liveRegion: true, child: Text(status!)),
          PlannerButton(
            label: 'Save activity',
            onPressed: () => checkActivity(save: true),
          ),
          OutlinedButton(
            onPressed: () => checkActivity(save: false),
            child: const Text('Check schedule conflict'),
          ),
        ],
      ),
    );
  }

  Future<void> chooseDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year - 1);
    final last = DateTime(now.year + 5);
    final value = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: date.isBefore(first) ? date : first,
      lastDate: date.isAfter(last) ? date : last,
    );
    if (mounted && value != null) {
      setState(() {
        date = value;
        status = null;
      });
    }
  }

  Future<void> chooseTime({required bool isStart}) async {
    final value = await showTimePicker(
      context: context,
      initialTime: isStart ? start : end,
    );
    if (!mounted || value == null) return;
    setState(() {
      if (isStart) {
        start = value;
      } else {
        end = value;
      }
      status = null;
    });
  }

  Future<void> checkActivity({required bool save}) async {
    final fieldsValid = !save || formKey.currentState!.validate();
    final activity = PlannerActivity(
      type: type,
      title: titleController.text.trim(),
      start: DateTime(
        date.year,
        date.month,
        date.day,
        start.hour,
        start.minute,
      ),
      end: DateTime(date.year, date.month, date.day, end.hour, end.minute),
      location: locationController.text.trim(),
    );

    if (!activity.end.isAfter(activity.start)) {
      setState(() => status = 'End time must be after start time.');
      return;
    }
    if (!fieldsValid) {
      setState(() => status = null);
      return;
    }

    final conflicts =
        widget.activities
            .where(
              (other) =>
                  !identical(other, existing) &&
                  DateUtils.isSameDay(activity.start, other.start) &&
                  activity.overlaps(other),
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));

    setState(
      () =>
          status = !save && conflicts.isEmpty ? 'No schedule conflicts.' : null,
    );
    if (conflicts.isNotEmpty) {
      FocusScope.of(context).unfocus();
      final confirmed = await showConflictWarning(conflicts, canSave: save);
      if (!mounted || !confirmed) return;
    }
    if (save) widget.onSave(activity);
  }

  Future<bool> showConflictWarning(
    List<PlannerActivity> conflicts, {
    required bool canSave,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) {
            final dates = MaterialLocalizations.of(context);
            return AlertDialog(
              title: const Text('Schedule conflict'),
              scrollable: true,
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('This time overlaps with:'),
                  for (final conflict in conflicts) ...[
                    const SizedBox(height: 12),
                    Text(
                      conflict.title,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(dates.formatFullDate(conflict.start)),
                    Text(
                      '${TimeOfDay.fromDateTime(conflict.start).format(context)}'
                      ' – ${TimeOfDay.fromDateTime(conflict.end).format(context)}',
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Change time'),
                ),
                if (canSave)
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Save anyway'),
                  ),
              ],
            );
          },
        ) ??
        false;
  }
}
