import 'dart:convert';

import 'assignment.dart';
import 'planner_activity.dart';
import 'planner_settings.dart';
import 'work_earnings.dart';

class PlannerData {
  const PlannerData({
    required this.activities,
    required this.assignments,
    required this.settings,
    this.unpaidBreakMinutes = 0,
    this.unpaidBreakWeek,
  });

  final List<PlannerActivity> activities;
  final List<Assignment> assignments;
  final PlannerSettings settings;
  final int unpaidBreakMinutes;
  final DateTime? unpaidBreakWeek;

  String encode() => jsonEncode({
    'activities': [
      for (final activity in activities)
        {
          'type': activity.type.name,
          'title': activity.title,
          'start': activity.start.toIso8601String(),
          'end': activity.end.toIso8601String(),
          'location': activity.location,
        },
    ],
    'assignments': [
      for (final assignment in assignments)
        {
          'title': assignment.title,
          'dueDate': assignment.dueDate.toIso8601String(),
          'priority': assignment.priority.name,
          'subject': assignment.subject,
          'notes': assignment.notes,
          'completed': assignment.completed,
        },
    ],
    'settings': {
      'hourlyRate': settings.hourlyRate,
      'assignmentReminders': settings.assignmentReminders,
      'shiftReminders': settings.shiftReminders,
      'darkMode': settings.darkMode,
    },
    'unpaidBreakMinutes': unpaidBreakMinutes,
    'unpaidBreakWeek': unpaidBreakWeek?.toIso8601String(),
  });

  static PlannerData? decode(String? saved) {
    if (saved == null) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(saved);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, Object?>) return null;

    final preferences = decoded['settings'];
    final settings = preferences is Map<String, Object?>
        ? _readSettings(preferences)
        : const PlannerSettings();
    final breakWeek = _date(decoded['unpaidBreakWeek']);
    final breakMinutes = decoded['unpaidBreakMinutes'];
    return PlannerData(
      activities: _readList(decoded['activities'], _readActivity),
      assignments: _readList(decoded['assignments'], _readAssignment),
      settings: settings,
      unpaidBreakWeek: breakWeek,
      unpaidBreakMinutes:
          breakWeek != null && breakMinutes is int && breakMinutes >= 0
          ? breakMinutes
          : 0,
    );
  }

  static List<T> _readList<T>(
    Object? value,
    T? Function(Map<String, Object?>) read,
  ) => [
    if (value is List<Object?>)
      for (final entry in value)
        if (entry is Map<String, Object?>) ?read(entry),
  ];

  static PlannerActivity? _readActivity(Map<String, Object?> entry) {
    final title = _text(entry['title']);
    final location = _text(entry['location']);
    final type = ActivityType.values
        .where((type) => type.name == entry['type'])
        .firstOrNull;
    final start = _date(entry['start']);
    final end = _date(entry['end']);
    if (title.isEmpty ||
        type == null ||
        start == null ||
        end == null ||
        !end.isAfter(start)) {
      return null;
    }
    return PlannerActivity(
      type: type,
      title: title,
      start: start,
      end: end,
      location: location,
    );
  }

  static Assignment? _readAssignment(Map<String, Object?> entry) {
    final title = _text(entry['title']);
    final dueDate = _date(entry['dueDate']);
    if (title.isEmpty || dueDate == null) return null;
    final priority = AssignmentPriority.values
        .where((priority) => priority.name == entry['priority'])
        .firstOrNull;
    return Assignment(
      title: title,
      dueDate: dueDate,
      priority: priority ?? AssignmentPriority.medium,
      subject: _text(entry['subject']),
      notes: _text(entry['notes']),
      completed: entry['completed'] == true,
    );
  }

  static PlannerSettings _readSettings(Map<String, Object?> entry) {
    const defaults = PlannerSettings();
    final rate = entry['hourlyRate'];
    final amount = rate is num ? rate.toDouble() : null;
    final assignments = entry['assignmentReminders'];
    final shifts = entry['shiftReminders'];
    final dark = entry['darkMode'];
    return PlannerSettings(
      hourlyRate: EarningsEstimate.isValidHourlyRate(amount)
          ? amount!
          : defaults.hourlyRate,
      assignmentReminders: assignments is bool
          ? assignments
          : defaults.assignmentReminders,
      shiftReminders: shifts is bool ? shifts : defaults.shiftReminders,
      darkMode: dark is bool ? dark : defaults.darkMode,
    );
  }

  static String _text(Object? value) => value is String ? value.trim() : '';

  static DateTime? _date(Object? value) {
    if (value is! String) return null;
    final date = DateTime.tryParse(value);
    return date?.toIso8601String() == value ? date : null;
  }
}
