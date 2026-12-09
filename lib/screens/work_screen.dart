import 'package:material_ui/material_ui.dart';

import '../models/work_earnings.dart';
import '../widgets/planner_widgets.dart';

String formatWorkHours(int minutes) =>
    (minutes / 60).toStringAsFixed(minutes % 60 == 0 ? 0 : 2);

String formatAustralianDollars(double amount) =>
    'AUD \$${amount.toStringAsFixed(2)}';

class WorkSummary extends StatelessWidget {
  const WorkSummary({
    super.key,
    required this.work,
    required this.hourlyRate,
    required this.unpaidBreakMinutes,
    required this.onCalculate,
  });

  final WeeklyWork work;
  final double hourlyRate;
  final int unpaidBreakMinutes;
  final VoidCallback onCalculate;

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final estimate = EarningsEstimate.calculate(
      workMinutes: work.totalMinutes,
      unpaidBreakMinutes: unpaidBreakMinutes,
      hourlyRate: hourlyRate,
    );

    return PlannerPage(
      title: 'Work summary',
      subtitle: "This week's work",
      children: [
        PlannerCard(
          'Total hours • ${formatWorkHours(work.totalMinutes)}',
          icon: Icons.schedule,
        ),
        if (estimate != null) ...[
          PlannerCard(
            'Estimated earnings • ${formatAustralianDollars(estimate.grossPay)}',
            icon: Icons.payments_outlined,
          ),
          if (unpaidBreakMinutes > 0)
            PlannerCard(
              'Paid hours • ${formatWorkHours(estimate.paidMinutes)}',
            ),
        ] else
          PlannerCard(
            unpaidBreakMinutes > work.totalMinutes
                ? 'Unpaid break exceeds the current weekly work hours.'
                : 'Enter a lower hourly rate to calculate earnings.',
            icon: Icons.error_outline,
          ),
        if (work.shifts.isEmpty) const PlannerCard('No work shifts this week.'),
        for (final shift in work.shifts)
          PlannerCard(
            '${dates.formatShortMonthDay(shift.activity.start)} • '
            '${shift.activity.title} • ${formatWorkHours(shift.minutes)} hours',
          ),
        PlannerButton(label: 'Calculate earnings', onPressed: onCalculate),
      ],
    );
  }
}

class EarningsCalculator extends StatefulWidget {
  const EarningsCalculator({
    super.key,
    required this.workMinutes,
    required this.hourlyRate,
    required this.unpaidBreakMinutes,
    required this.result,
    required this.onCalculate,
    required this.onBack,
    required this.onEdit,
  });

  final int workMinutes;
  final double hourlyRate;
  final int unpaidBreakMinutes;
  final EarningsEstimate? result;
  final void Function(double rate, int breakMinutes, EarningsEstimate result)
  onCalculate;
  final VoidCallback onBack;
  final VoidCallback onEdit;

  @override
  State<EarningsCalculator> createState() => _EarningsCalculatorState();
}

class _EarningsCalculatorState extends State<EarningsCalculator> {
  final formKey = GlobalKey<FormState>();
  late final rate = TextEditingController(text: widget.hourlyRate.toString());
  late final unpaidBreak = TextEditingController(
    text: widget.unpaidBreakMinutes.toString(),
  );
  String? calculationError;

  @override
  void dispose() {
    rate.dispose();
    unpaidBreak.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final estimate = widget.result;
    if (estimate != null) {
      return PlannerPage(
        title: 'Earnings result',
        subtitle: 'Estimated gross pay',
        children: [
          PlannerCard(
            formatAustralianDollars(estimate.grossPay),
            icon: Icons.payments_outlined,
          ),
          PlannerCard(
            'Paid hours • ${formatWorkHours(estimate.paidMinutes)}',
            icon: Icons.schedule,
          ),
          PlannerButton(
            label: 'Back to work summary',
            onPressed: widget.onBack,
          ),
          TextButton(
            onPressed: widget.onEdit,
            child: const Text('Edit estimate'),
          ),
        ],
      );
    }

    return Form(
      key: formKey,
      child: PlannerPage(
        title: 'Earnings calculator',
        subtitle: 'Estimate your gross pay',
        children: [
          PlannerCard(
            'Scheduled hours • ${formatWorkHours(widget.workMinutes)}',
            icon: Icons.schedule,
          ),
          TextFormField(
            controller: rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Hourly pay rate (AUD)',
              prefixText: '\$',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final amount = double.tryParse(value ?? '');
              if (!EarningsEstimate.isValidHourlyRate(amount)) {
                return 'Enter a valid non-negative hourly rate';
              }
              return null;
            },
          ),
          TextFormField(
            controller: unpaidBreak,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Weekly unpaid break (minutes)',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final minutes = int.tryParse((value ?? '').trim(), radix: 10);
              if (minutes == null || minutes < 0) {
                return 'Enter whole minutes of zero or more';
              }
              if (minutes > widget.workMinutes) {
                return 'Break cannot exceed scheduled work time';
              }
              return null;
            },
          ),
          if (calculationError case final message?)
            Semantics(liveRegion: true, child: Text(message)),
          PlannerButton(
            label: 'Calculate gross earnings',
            onPressed: calculate,
          ),
          TextButton(
            onPressed: widget.onBack,
            child: const Text('Back to work summary'),
          ),
        ],
      ),
    );
  }

  void calculate() {
    setState(() => calculationError = null);
    if (!formKey.currentState!.validate()) return;
    final payRate = double.parse(rate.text);
    final breakMinutes = int.parse(unpaidBreak.text.trim(), radix: 10);
    final estimate = EarningsEstimate.calculate(
      workMinutes: widget.workMinutes,
      unpaidBreakMinutes: breakMinutes,
      hourlyRate: payRate,
    );
    if (estimate == null) {
      setState(() => calculationError = 'Enter a lower hourly rate.');
      return;
    }
    widget.onCalculate(payRate, breakMinutes, estimate);
  }
}
