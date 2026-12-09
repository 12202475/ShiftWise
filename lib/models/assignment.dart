enum AssignmentPriority {
  low('Low'),
  medium('Medium'),
  high('High');

  const AssignmentPriority(this.label);
  final String label;
}

enum AssignmentStatus {
  overdue('Overdue'),
  dueToday('Due today'),
  upcoming('Upcoming'),
  completed('Completed');

  const AssignmentStatus(this.label);
  final String label;
}

class Assignment {
  const Assignment({
    required this.title,
    required this.dueDate,
    required this.priority,
    this.subject = '',
    this.notes = '',
    this.completed = false,
  });

  final String title;
  final DateTime dueDate;
  final AssignmentPriority priority;
  final String subject;
  final String notes;
  final bool completed;

  AssignmentStatus statusOn(DateTime date) {
    if (completed) return AssignmentStatus.completed;
    final today = DateTime(date.year, date.month, date.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    if (dueDay.isBefore(today)) return AssignmentStatus.overdue;
    if (dueDay == today) return AssignmentStatus.dueToday;
    return AssignmentStatus.upcoming;
  }

  Assignment markCompleted() => Assignment(
    title: title,
    dueDate: dueDate,
    priority: priority,
    subject: subject,
    notes: notes,
    completed: true,
  );
}
