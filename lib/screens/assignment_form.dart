import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';
import '../widgets/planner_widgets.dart';

class AssignmentForm extends StatefulWidget {
  const AssignmentForm({
    super.key,
    required this.today,
    required this.onSave,
    required this.onCancel,
    this.assignment,
  });

  final DateTime today;
  final Assignment? assignment;
  final ValueChanged<Assignment> onSave;
  final VoidCallback onCancel;

  @override
  State<AssignmentForm> createState() => _AssignmentFormState();
}

class _AssignmentFormState extends State<AssignmentForm> {
  final formKey = GlobalKey<FormState>();
  late final title = TextEditingController(text: widget.assignment?.title);
  late final subject = TextEditingController(text: widget.assignment?.subject);
  late final notes = TextEditingController(text: widget.assignment?.notes);
  late DateTime? dueDate = widget.assignment?.dueDate;
  late AssignmentPriority priority =
      widget.assignment?.priority ?? AssignmentPriority.medium;

  @override
  void dispose() {
    title.dispose();
    subject.dispose();
    notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final selectedDate = dueDate;
    return Form(
      key: formKey,
      child: PlannerPage(
        title: widget.assignment == null ? 'Add assignment' : 'Edit assignment',
        subtitle: 'Keep track of deadlines',
        children: [
          TextFormField(
            controller: title,
            decoration: const InputDecoration(
              labelText: 'Title',
              border: OutlineInputBorder(),
            ),
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Enter a title' : null,
          ),
          TextFormField(
            controller: subject,
            decoration: const InputDecoration(
              labelText: 'Subject (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          FormField<DateTime>(
            initialValue: selectedDate,
            validator: (value) => value == null ? 'Select a due date' : null,
            builder: (field) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    selectedDate == null
                        ? 'Choose due date'
                        : 'Due date • ${dates.formatFullDate(selectedDate)}',
                  ),
                  onPressed: () => chooseDueDate(field),
                ),
                if (field.errorText case final message?)
                  Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
          DropdownButtonFormField<AssignmentPriority>(
            initialValue: priority,
            decoration: const InputDecoration(
              labelText: 'Priority',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final option in AssignmentPriority.values)
                DropdownMenuItem(value: option, child: Text(option.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => priority = value);
            },
          ),
          TextFormField(
            controller: notes,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          PlannerButton(label: 'Save assignment', onPressed: save),
          OutlinedButton(
            onPressed: widget.onCancel,
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  Future<void> chooseDueDate(FormFieldState<DateTime> field) async {
    final date = dueDate ?? widget.today;
    final selected = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(widget.today.year - 5),
      lastDate: DateTime(widget.today.year + 10, 12, 31),
    );
    if (!mounted || selected == null) return;
    field.didChange(selected);
    setState(() => dueDate = selected);
  }

  void save() {
    if (!formKey.currentState!.validate()) return;
    widget.onSave(
      Assignment(
        title: title.text.trim(),
        subject: subject.text.trim(),
        dueDate: dueDate!,
        priority: priority,
        notes: notes.text.trim(),
        completed: widget.assignment?.completed ?? false,
      ),
    );
  }
}
