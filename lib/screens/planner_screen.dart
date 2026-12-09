import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';
import '../models/planner_activity.dart';
import '../models/planner_data.dart';
import '../models/planner_settings.dart';
import '../models/work_earnings.dart';
import '../services/demo_accounts.dart';
import '../widgets/planner_widgets.dart';
import 'activity_form.dart';
import 'assignment_form.dart';
import 'assignments_screen.dart';
import 'calendar_screen.dart';
import 'settings_screen.dart';
import 'work_screen.dart';

enum _AssignmentPage { list, details, form, completed }

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({
    super.key,
    required this.initialData,
    required this.user,
    required this.now,
    required this.onSave,
    required this.onLogout,
    required this.onDisplayChanged,
  });

  final PlannerData? initialData;
  final LocalUser user;
  final DateTime Function() now;
  final Future<void> Function(PlannerData) onSave;
  final Future<void> Function() onLogout;
  final ValueChanged<bool> onDisplayChanged;

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  late final assignments =
      widget.initialData?.assignments.toList() ?? <Assignment>[];
  late final activities =
      widget.initialData?.activities.toList() ?? <PlannerActivity>[];
  Timer? refreshTimer;
  late final AppLifecycleListener lifecycle;

  int selectedTab = 0;
  bool showSettings = false;
  bool showActivityForm = false;
  bool showEarningsCalculator = false;
  EarningsEstimate? earningsResult;
  late int unpaidBreakMinutes = widget.initialData?.unpaidBreakMinutes ?? 0;
  late DateTime? unpaidBreakWeek = widget.initialData?.unpaidBreakWeek;
  PlannerActivity? editingActivity;
  ActivityType? calendarFilter;
  DateTime? calendarWeek;
  late PlannerSettings settings =
      widget.initialData?.settings ?? const PlannerSettings();
  _AssignmentPage assignmentPage = _AssignmentPage.list;
  Assignment? selectedAssignment;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(onResume: refreshClock);
    scheduleRefresh();
  }

  void scheduleRefresh() {
    final now = widget.now();
    refreshTimer = Timer(
      const Duration(minutes: 1) -
          Duration(
            seconds: now.second,
            milliseconds: now.millisecond,
            microseconds: now.microsecond,
          ),
      refreshClock,
    );
  }

  void refreshClock() {
    refreshTimer?.cancel();
    setState(() {});
    scheduleRefresh();
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final now = widget.now();
    final currentDate = DateUtils.dateOnly(now);
    final currentWeek = startOfWeek(currentDate);
    final sorted = [...activities]..sort((a, b) => a.start.compareTo(b.start));
    final upcoming = sorted.where((activity) => !activity.start.isBefore(now));
    final nextClass = upcoming
        .where((a) => a.type == ActivityType.university)
        .firstOrNull;
    final nextShift = upcoming
        .where((a) => a.type == ActivityType.work)
        .firstOrNull;
    final weeklyWork = WeeklyWork(activities: sorted, weekStart: currentWeek);
    final weeklyBreak = unpaidBreakWeek == currentWeek ? unpaidBreakMinutes : 0;
    final hours = formatWorkHours(weeklyWork.totalMinutes);
    final orderedAssignments = [...assignments]
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final pendingAssignments = orderedAssignments
        .where((assignment) => !assignment.completed)
        .toList();
    final estimate = EarningsEstimate.calculate(
      workMinutes: weeklyWork.totalMinutes,
      unpaidBreakMinutes: weeklyBreak,
      hourlyRate: settings.hourlyRate,
    );
    final Widget body;

    if (showSettings) {
      body = SettingsScreen(
        settings: settings,
        user: widget.user,
        onLogout: widget.onLogout,
        onSave: (value) async {
          setState(() => settings = value);
          widget.onDisplayChanged(value.darkMode);
          await persist(successMessage: 'Settings saved');
        },
      );
    } else if (showActivityForm) {
      body = ActivityForm(
        activities: activities,
        initialDate: selectedTab == 1
            ? calendarWeek ?? currentDate
            : currentDate,
        existingActivity: editingActivity,
        onSave: saveActivity,
      );
    } else {
      body = switch (selectedTab) {
        1 => CalendarScreen(
          weekStart: calendarWeek ?? currentWeek,
          activities: sorted,
          filter: calendarFilter,
          onWeekChanged: (date) =>
              setState(() => calendarWeek = date == currentWeek ? null : date),
          onFilterChanged: (type) => setState(() => calendarFilter = type),
          onAdd: openActivityForm,
          onEdit: openActivityForm,
          onDelete: confirmDelete,
        ),
        2 => buildAssignments(orderedAssignments, currentDate),
        3 =>
          showEarningsCalculator
              ? EarningsCalculator(
                  workMinutes: weeklyWork.totalMinutes,
                  hourlyRate: settings.hourlyRate,
                  unpaidBreakMinutes: weeklyBreak,
                  result: earningsResult,
                  onCalculate: (rate, minutes, estimate) {
                    setState(() {
                      settings = settings.withHourlyRate(rate);
                      unpaidBreakMinutes = minutes;
                      unpaidBreakWeek = currentWeek;
                      earningsResult = estimate;
                    });
                    persist();
                  },
                  onBack: () => setState(closeEarningsCalculator),
                  onEdit: () => setState(() => earningsResult = null),
                )
              : WorkSummary(
                  work: weeklyWork,
                  hourlyRate: settings.hourlyRate,
                  unpaidBreakMinutes: weeklyBreak,
                  onCalculate: () =>
                      setState(() => showEarningsCalculator = true),
                ),
        _ => PlannerPage(
          title: 'Dashboard',
          subtitle: 'Hi, ${widget.user.firstName}',
          children: [
            PlannerCard(
              dates.formatFullDate(currentDate),
              icon: Icons.today_outlined,
            ),
            PlannerCard(
              nextClass == null
                  ? 'No upcoming classes'
                  : 'Next class • ${activityLabel(nextClass, dates)}',
              icon: Icons.school_outlined,
            ),
            PlannerCard(
              nextShift == null
                  ? 'No upcoming shifts'
                  : 'Next shift • ${activityLabel(nextShift, dates)}',
              icon: Icons.work_outline,
            ),
            if (pendingAssignments.isEmpty)
              const PlannerCard(
                'No pending assignments',
                icon: Icons.assignment_outlined,
              ),
            for (final assignment in pendingAssignments.take(3))
              PlannerCard(
                '${assignment.statusOn(currentDate) == AssignmentStatus.overdue ? 'Assignment overdue' : 'Assignment due'}'
                ' • ${assignment.title} ${dates.formatShortMonthDay(assignment.dueDate)}',
                icon: Icons.assignment_outlined,
                onTap: () => viewAssignment(assignment),
              ),
            PlannerCard('This week • $hours work hours', icon: Icons.schedule),
            PlannerCard(
              estimate == null
                  ? 'Weekly earnings unavailable • Check rate and breaks'
                  : 'Estimated weekly earnings • ${formatAustralianDollars(estimate.grossPay)}',
              icon: Icons.payments_outlined,
            ),
            PlannerCard(
              'Assignments • ${pendingAssignments.length} pending'
              ' • ${assignments.length - pendingAssignments.length} completed',
              icon: Icons.checklist,
            ),
            PlannerButton(label: '+ Add activity', onPressed: openActivityForm),
            PlannerButton(
              label: 'Settings',
              onPressed: () => setState(() => showSettings = true),
            ),
          ],
        ),
      };
    }

    return PopScope(
      canPop: !showSettings && !showActivityForm && selectedTab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          setState(() {
            if (selectedTab == 2 && assignmentPage != _AssignmentPage.list) {
              backToAssignments();
            } else if (earningsResult != null) {
              earningsResult = null;
            } else if (showEarningsCalculator) {
              closeEarningsCalculator();
            } else if (!showSettings && !showActivityForm) {
              selectedTab = 0;
            }
            showSettings = false;
            showActivityForm = false;
          });
        }
      },
      child: Scaffold(
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedTab,
          onDestinationSelected: (index) => setState(() {
            selectedTab = index;
            showSettings = false;
            showActivityForm = false;
            closeEarningsCalculator();
            assignmentPage = _AssignmentPage.list;
            selectedAssignment = null;
          }),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              label: 'Calendar',
            ),
            NavigationDestination(icon: Icon(Icons.checklist), label: 'Tasks'),
            NavigationDestination(
              icon: Icon(Icons.work_outline),
              label: 'Work',
            ),
          ],
        ),
      ),
    );
  }

  void closeEarningsCalculator() {
    earningsResult = null;
    showEarningsCalculator = false;
  }

  Widget buildAssignments(List<Assignment> ordered, DateTime currentDate) {
    final assignment = selectedAssignment;
    return switch (assignmentPage) {
      _AssignmentPage.list => AssignmentsScreen(
        assignments: ordered,
        today: currentDate,
        onAdd: () => setState(() => assignmentPage = _AssignmentPage.form),
        onView: viewAssignment,
      ),
      _AssignmentPage.form => AssignmentForm(
        assignment: assignment,
        today: currentDate,
        onSave: saveAssignment,
        onCancel: () => setState(backToAssignments),
      ),
      _AssignmentPage.details => AssignmentDetails(
        assignment: assignment!,
        today: currentDate,
        onEdit: () => setState(() => assignmentPage = _AssignmentPage.form),
        onComplete: completeAssignment,
        onDelete: () => confirmAssignmentDelete(assignment),
        onBack: () => setState(backToAssignments),
      ),
      _AssignmentPage.completed => PlannerPage(
        title: 'Assignment completed',
        subtitle: 'Your task has been marked complete',
        children: [
          PlannerCard(assignment!.title, icon: Icons.task_alt),
          PlannerButton(
            label: 'Back to assignments',
            onPressed: () => setState(backToAssignments),
          ),
        ],
      ),
    };
  }

  void viewAssignment(Assignment assignment) => setState(() {
    selectedTab = 2;
    selectedAssignment = assignment;
    assignmentPage = _AssignmentPage.details;
  });

  void backToAssignments() {
    if (assignmentPage == _AssignmentPage.form && selectedAssignment != null) {
      assignmentPage = _AssignmentPage.details;
    } else {
      assignmentPage = _AssignmentPage.list;
      selectedAssignment = null;
    }
  }

  void saveAssignment(Assignment assignment) {
    setState(() {
      final existing = selectedAssignment;
      if (existing == null) {
        assignments.add(assignment);
      } else {
        assignments[assignments.indexOf(existing)] = assignment;
      }
      selectedAssignment = assignment;
      assignmentPage = _AssignmentPage.details;
    });
    persist();
  }

  void completeAssignment() {
    setState(() {
      final current = selectedAssignment!;
      final completed = current.markCompleted();
      assignments[assignments.indexOf(current)] = completed;
      selectedAssignment = completed;
      assignmentPage = _AssignmentPage.completed;
    });
    persist();
  }

  Future<void> confirmAssignmentDelete(Assignment assignment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete assignment?'),
        content: Text('Remove "${assignment.title}" from your list?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      setState(() {
        assignments.remove(assignment);
        backToAssignments();
      });
      await persist();
    }
  }

  DateTime startOfWeek(DateTime date) =>
      DateUtils.addDaysToDate(date, 1 - date.weekday);

  void openActivityForm([PlannerActivity? activity]) => setState(() {
    editingActivity = activity;
    showActivityForm = true;
  });

  void saveActivity(PlannerActivity activity) {
    setState(() {
      final existing = editingActivity;
      final index = existing == null ? -1 : activities.indexOf(existing);
      if (index == -1) {
        activities.add(activity);
      } else {
        activities[index] = activity;
      }
      final savedWeek = startOfWeek(activity.start);
      calendarWeek = savedWeek == startOfWeek(widget.now()) ? null : savedWeek;
      if (calendarFilter != activity.type) calendarFilter = null;
      showActivityForm = false;
    });
    persist();
  }

  Future<void> confirmDelete(PlannerActivity activity) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete activity?'),
        content: Text('Remove "${activity.title}" from your schedule?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete activity'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      setState(() => activities.remove(activity));
      await persist();
    }
  }

  Future<void> persist({String? successMessage}) async {
    try {
      await widget.onSave(
        PlannerData(
          activities: activities,
          assignments: assignments,
          settings: settings,
          unpaidBreakMinutes: unpaidBreakMinutes,
          unpaidBreakWeek: unpaidBreakWeek,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Could not save your changes to this device.'),
            action: SnackBarAction(label: 'Retry', onPressed: () => persist()),
          ),
        );
      }
      return;
    }
    if (mounted && successMessage != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(successMessage)));
    }
  }

  String activityLabel(PlannerActivity activity, MaterialLocalizations dates) =>
      '${activity.title} • ${dates.formatShortMonthDay(activity.start)}'
      ' • ${dates.formatTimeOfDay(TimeOfDay.fromDateTime(activity.start))}';
}
