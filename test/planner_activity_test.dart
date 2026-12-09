import 'package:flutter_test/flutter_test.dart';
import 'package:shiftwise/models/planner_activity.dart';

PlannerActivity activityAt(int day, int startHour, int endHour) {
  return PlannerActivity(
    type: ActivityType.university,
    title: 'Class',
    start: DateTime(2026, 12, day, startHour),
    end: DateTime(2026, 12, day, endHour),
    location: 'Campus',
  );
}

void main() {
  test('Conflicts include partial, contained and identical time slots', () {
    final activity = activityAt(9, 10, 12);
    expect(activity.overlaps(activityAt(9, 9, 11)), isTrue);
    expect(activity.overlaps(activityAt(9, 11, 13)), isTrue);
    expect(activity.overlaps(activityAt(9, 10, 11)), isTrue);
    expect(activity.overlaps(activityAt(9, 10, 12)), isTrue);
  });

  test(
    'Back-to-back activities and the same time on another day are allowed',
    () {
      final activity = activityAt(9, 10, 12);
      expect(activity.overlaps(activityAt(9, 8, 10)), isFalse);
      expect(activity.overlaps(activityAt(9, 12, 13)), isFalse);
      expect(activity.overlaps(activityAt(10, 10, 12)), isFalse);
    },
  );
}
