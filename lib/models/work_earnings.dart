import 'planner_activity.dart';

class WeeklyWork {
  WeeklyWork({
    required Iterable<PlannerActivity> activities,
    required DateTime weekStart,
  }) {
    final weekEnd = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day + 7,
    );
    for (final activity in activities) {
      if (activity.type != ActivityType.work) continue;
      final start = activity.start.isBefore(weekStart)
          ? weekStart
          : activity.start;
      final end = activity.end.isAfter(weekEnd) ? weekEnd : activity.end;
      final minutes = end.difference(start).inMinutes;
      if (minutes > 0) _shifts.add((activity: activity, minutes: minutes));
    }
  }

  final _shifts = <({PlannerActivity activity, int minutes})>[];

  Iterable<({PlannerActivity activity, int minutes})> get shifts => _shifts;

  int get totalMinutes =>
      _shifts.fold(0, (total, shift) => total + shift.minutes);
}

class EarningsEstimate {
  const EarningsEstimate._(this.paidMinutes, this.grossPay);

  final int paidMinutes;
  final double grossPay;

  static bool isValidHourlyRate(double? rate) =>
      rate != null && rate.isFinite && rate >= 0;

  static EarningsEstimate? calculate({
    required int workMinutes,
    required int unpaidBreakMinutes,
    required double hourlyRate,
  }) {
    if (workMinutes < 0 ||
        unpaidBreakMinutes < 0 ||
        unpaidBreakMinutes > workMinutes ||
        !isValidHourlyRate(hourlyRate)) {
      return null;
    }

    final paidMinutes = workMinutes - unpaidBreakMinutes;
    final grossPay = (paidMinutes / 60) * hourlyRate;
    return grossPay.isFinite ? EarningsEstimate._(paidMinutes, grossPay) : null;
  }
}
