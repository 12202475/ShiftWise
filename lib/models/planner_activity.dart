enum ActivityType {
  university('University class'),
  work('Work shift');

  const ActivityType(this.label);

  final String label;
}

class PlannerActivity {
  const PlannerActivity({
    required this.type,
    required this.title,
    required this.start,
    required this.end,
    required this.location,
  });

  final ActivityType type;
  final String title;
  final DateTime start;
  final DateTime end;
  final String location;

  bool overlaps(PlannerActivity other) =>
      start.isBefore(other.end) && end.isAfter(other.start);
}
