import 'package:flutter_test/flutter_test.dart';
import 'package:shiftwise/models/planner_activity.dart';
import 'package:shiftwise/models/work_earnings.dart';

void main() {
  final monday = DateTime(2026, 12, 7);

  test('Weekly hours include only work time inside Monday through Sunday', () {
    final work = WeeklyWork(
      weekStart: monday,
      activities: [
        shift(DateTime(2026, 12, 6, 23), DateTime(2026, 12, 7, 1)),
        shift(DateTime(2026, 12, 9, 9), DateTime(2026, 12, 9, 12, 30)),
        shift(DateTime(2026, 12, 13, 23), DateTime(2026, 12, 14, 1)),
        shift(DateTime(2026, 12, 14, 9), DateTime(2026, 12, 14, 11)),
        shift(DateTime(2026, 12, 10, 15), DateTime(2026, 12, 10, 12)),
        shift(
          DateTime(2026, 12, 9, 12),
          DateTime(2026, 12, 9, 15),
          type: ActivityType.university,
        ),
      ],
    );
    expect(work.shifts.map((shift) => shift.minutes), [60, 210, 60]);
    expect(work.totalMinutes, 330);
    expect(WeeklyWork(activities: [], weekStart: monday).totalMinutes, 0);
  });

  test(
    'Unpaid minutes are subtracted before multiplying by the hourly rate',
    () {
      final estimate = EarningsEstimate.calculate(
        workMinutes: 450,
        unpaidBreakMinutes: 35,
        hourlyRate: 27.50,
      )!;
      expect(estimate.paidMinutes, 415);
      expect(estimate.grossPay, closeTo(190.208333, 0.000001));
      expect(estimate.grossPay.toStringAsFixed(2), '190.21');
    },
  );

  test('Zero paid time or a zero hourly rate yields zero gross pay', () {
    expect(estimate(work: 60, unpaid: 60)?.grossPay, 0);
    expect(estimate(work: 0)?.grossPay, 0);
    expect(estimate(work: 60, rate: 0)?.grossPay, 0);
    expect(estimate(work: 60)?.grossPay, 25);
  });

  test(
    'Negative work, invalid rates and excessive breaks cannot yield pay',
    () {
      expect(estimate(work: -60), isNull);
      expect(estimate(work: 60, unpaid: -1), isNull);
      expect(estimate(work: 60, unpaid: 61), isNull);
      expect(estimate(work: 0, unpaid: 1), isNull);
      expect(estimate(work: 60, rate: -1), isNull);
      expect(estimate(work: 60, rate: double.nan), isNull);
      expect(estimate(work: 60, rate: double.infinity), isNull);
      expect(estimate(work: 120, rate: double.maxFinite), isNull);
    },
  );
}

PlannerActivity shift(
  DateTime start,
  DateTime end, {
  ActivityType type = ActivityType.work,
}) => PlannerActivity(
  type: type,
  start: start,
  end: end,
  title: 'Activity',
  location: 'Sydney',
);

EarningsEstimate? estimate({
  required int work,
  int unpaid = 0,
  double rate = 25,
}) => EarningsEstimate.calculate(
  workMinutes: work,
  unpaidBreakMinutes: unpaid,
  hourlyRate: rate,
);
