import 'dart:convert';

import 'package:shiftwise/models/assignment.dart';
import 'package:shiftwise/models/planner_activity.dart';
import 'package:shiftwise/models/planner_data.dart';
import 'package:shiftwise/models/planner_settings.dart';
import 'package:shiftwise/services/planner_storage.dart';
import 'package:shiftwise/services/demo_accounts.dart';

DateTime plannerTestNow() => DateTime(2026, 12, 9, 8);

DemoAccounts signedInTestAccount() => DemoAccounts(
  read: () async => jsonEncode({
    'name': 'Alex Student',
    'email': 'alex@example.com',
    'salt': base64Encode(List.filled(16, 0)),
    'hash': base64Encode(List.filled(32, 0)),
    'signedIn': true,
  }),
  write: (_) async {},
);

final samplePlanner = PlannerData(
  activities: [
    sampleActivity(ActivityType.university, 'UX Design', 9, 10, 11),
    sampleActivity(ActivityType.university, 'Tutorial', 10, 11, 12),
    for (final day in [9, 10, 12])
      sampleActivity(ActivityType.work, 'Retail', day, 16, 22),
  ],
  assignments: [
    Assignment(
      title: 'UX Report',
      dueDate: DateTime(2026, 12, 14),
      priority: AssignmentPriority.high,
    ),
    Assignment(
      title: 'Cybersecurity tutorial',
      dueDate: DateTime(2026, 12, 16),
      priority: AssignmentPriority.medium,
    ),
  ],
  settings: const PlannerSettings(),
);

PlannerActivity sampleActivity(
  ActivityType type,
  String title,
  int day,
  int start,
  int end,
) => PlannerActivity(
  type: type,
  title: title,
  start: DateTime(2026, 12, day, start),
  end: DateTime(2026, 12, day, end),
  location: 'Campus',
);

class TestPlannerStorage {
  String? contents;

  PlannerStorage open() => PlannerStorage(
    read: () async => contents,
    write: (value) async => contents = value,
  );
}
