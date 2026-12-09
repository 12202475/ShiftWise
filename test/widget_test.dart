import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftwise/main.dart' show ShiftWiseApp;
import 'package:shiftwise/models/assignment.dart';
import 'package:shiftwise/models/planner_activity.dart';
import 'package:shiftwise/models/planner_data.dart';
import 'package:shiftwise/models/planner_settings.dart';
import 'package:shiftwise/services/planner_storage.dart';

import 'test_planner_storage.dart';

void main() {
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);

  testWidgets('An authenticated account can start with an empty planner', (
    tester,
  ) async {
    setPhoneSize(tester);
    await tester.pumpWidget(
      ShiftWiseApp(
        storage: TestPlannerStorage().open(),
        now: plannerTestNow,
        accounts: signedInTestAccount(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('No upcoming classes'), findsOneWidget);
    expect(find.text('No upcoming shifts'), findsOneWidget);
    expect(find.text('No pending assignments'), findsOneWidget);
    expect(find.text('Estimated weekly earnings • AUD \$0.00'), findsOneWidget);
  });

  testWidgets('Dashboard date and weekly totals roll over while open', (
    tester,
  ) async {
    setPhoneSize(tester);
    var now = DateTime(2026, 12, 13, 23, 59, 59);
    final disk = TestPlannerStorage()..contents = samplePlanner.encode();
    await tester.pumpWidget(
      ShiftWiseApp(
        storage: disk.open(),
        now: () => now,
        accounts: signedInTestAccount(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sunday, December 13, 2026'), findsOneWidget);
    expect(find.text('This week • 18 work hours'), findsOneWidget);
    now = DateTime(2026, 12, 14);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Monday, December 14, 2026'), findsOneWidget);
    expect(find.text('This week • 0 work hours'), findsOneWidget);
    expect(find.text('Estimated weekly earnings • AUD \$0.00'), findsOneWidget);
  });

  for (final size in [const Size(390, 844), const Size(360, 800)]) {
    testWidgets('Foundation fits ${size.width} × ${size.height}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await openDashboard(tester);

      expect(find.textContaining('Next class'), findsOneWidget);
      expect(find.textContaining('Next shift'), findsOneWidget);
      expect(find.textContaining('Assignment due'), findsWidgets);
      expect(find.text('This week • 18 work hours'), findsOneWidget);
      expectNavigation();

      for (final destination in {
        'Calendar': 'Your work and study schedule',
        'Tasks': 'Assignments',
        'Work': 'Work summary',
      }.entries) {
        await tester.tap(find.text(destination.key));
        await tester.pumpAndSettle();
        expect(find.text(destination.value), findsOneWidget);
        expectNavigation();
      }

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Settings');
      expect(find.text('Manage your preferences'), findsOneWidget);
      await scrollTo(tester, 'Save settings');
      expect(find.text('Save settings').hitTestable(), findsOneWidget);
      expectNavigation();
      expect(tester.takeException(), isNull);

      await pressBack(tester);
      expect(find.text('Dashboard'), findsOneWidget);
      await tapText(tester, '+ Add activity');
      await scrollTo(tester, 'Save activity');
      expect(find.text('Save activity').hitTestable(), findsOneWidget);
      await pressBack(tester);
      expect(find.text('Dashboard'), findsOneWidget);

      await tapText(tester, 'Tasks');
      await tapText(tester, '+ Add assignment');
      await scrollTo(tester, 'Save assignment');
      expect(find.text('Save assignment').hitTestable(), findsOneWidget);
      await pressBack(tester);
      expect(find.text('Assignments'), findsOneWidget);
      expectNavigation();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Back from assignment editing and confirmation preserves the assignment',
    (tester) async {
      setPhoneSize(tester);
      await openDashboard(tester);
      await tapText(tester, 'Tasks');
      await tester.tap(find.textContaining(RegExp(r'^UX Report •')));
      await tester.pumpAndSettle();
      await tapText(tester, 'Edit assignment');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Unsaved title',
      );
      await pressBack(tester);
      expect(find.text('Assignment details'), findsOneWidget);
      expect(find.text('UX Report'), findsOneWidget);
      expect(find.text('Unsaved title'), findsNothing);
      await tapText(tester, 'Delete assignment');
      expect(find.text('Delete assignment?'), findsOneWidget);
      await pressBack(tester);
      expect(find.text('Delete assignment?'), findsNothing);
      expect(find.text('UX Report'), findsOneWidget);
      await pressBack(tester);
      expect(find.text('Assignments'), findsOneWidget);
      await pressBack(tester);
      expect(find.text('Dashboard'), findsOneWidget);
    },
  );

  testWidgets('An empty saved planner survives a failed load and retry', (
    tester,
  ) async {
    setPhoneSize(tester);
    const empty = PlannerData(
      activities: [],
      assignments: [],
      settings: PlannerSettings(),
    );
    var reads = 0;
    final storage = PlannerStorage(
      read: () async {
        if (++reads == 1) throw StateError('Storage unavailable');
        return empty.encode();
      },
      write: (_) async => fail('Loading must not overwrite local data'),
    );
    await tester.pumpWidget(
      ShiftWiseApp(
        storage: storage,
        now: plannerTestNow,
        accounts: signedInTestAccount(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load ShiftWise'), findsOneWidget);
    await tapText(tester, 'Try again');
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('No upcoming classes'), findsOneWidget);
    expect(find.text('No upcoming shifts'), findsOneWidget);
    expect(find.text('No pending assignments'), findsOneWidget);
    await tapText(tester, 'Calendar');
    expect(find.text('No matching activities this week.'), findsOneWidget);
    await tapText(tester, 'Tasks');
    expect(find.text('No pending assignments.'), findsOneWidget);
    expect(find.text('No completed assignments.'), findsOneWidget);
    await tapText(tester, 'Work');
    expect(find.text('No work shifts this week.'), findsOneWidget);
    expect(find.text('Estimated earnings • AUD \$0.00'), findsOneWidget);
    expect(reads, 2);
  });

  testWidgets(
    'Dashboard skips finished activities and long assignment content stays usable',
    (tester) async {
      setPhoneSize(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final now = plannerTestNow();
      final title = List.filled(
        4,
        'Interaction design research and analysis',
      ).join(' ');
      final notes = List.filled(
        12,
        'Review the interview notes and confirm the findings.',
      ).join(' ');
      final disk = TestPlannerStorage();
      await disk.open().save(
        PlannerData(
          activities: [
            for (final (title, offset) in [
              ('Finished lecture', -1),
              ('Later lecture', 2),
            ])
              PlannerActivity(
                type: ActivityType.university,
                title: title,
                start: now.add(Duration(hours: offset)),
                end: now.add(Duration(hours: offset + 1)),
                location: 'Campus',
              ),
          ],
          assignments: [
            Assignment(
              title: title,
              dueDate: now,
              priority: AssignmentPriority.high,
              notes: notes,
            ),
          ],
          settings: const PlannerSettings(),
        ),
      );
      await tester.pumpWidget(
        ShiftWiseApp(
          storage: disk.open(),
          now: plannerTestNow,
          accounts: signedInTestAccount(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Next class • Later lecture'), findsOneWidget);
      expect(find.textContaining('Finished lecture'), findsNothing);
      await tapText(tester, 'Tasks');
      final assignment = find.textContaining(title);
      await tester.ensureVisible(assignment);
      await tester.tap(assignment);
      await tester.pumpAndSettle();
      expect(find.text('Status • Due today'), findsOneWidget);
      expect(find.textContaining(notes), findsOneWidget);
      await scrollTo(tester, 'Back to assignments');
      expect(find.text('Back to assignments').hitTestable(), findsOneWidget);
      expectNavigation();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('A saved pay rate updates estimated earnings', (tester) async {
    await openDashboard(tester);
    await scrollTo(tester, 'Settings');
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '30');
    await scrollTo(tester, 'Save settings');
    await tester.tap(find.text('Save settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings saved'), findsOneWidget);

    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    expect(find.text('Estimated earnings • AUD \$540.00'), findsOneWidget);
  });

  testWidgets('Reopening restores settings, completion and activity deletion', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final disk = TestPlannerStorage();
    await openDashboard(tester, disk: disk);

    await tapText(tester, 'Settings');
    expect(find.text('Work preferences'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Application preferences'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '32.5');
    await tapText(tester, 'Assignment reminders');
    await tapText(tester, 'Dark display');
    await scrollTo(tester, 'Save settings');
    await tapText(tester, 'Save settings');
    expect(find.text('Settings saved'), findsOneWidget);

    await tapText(tester, 'Tasks');
    await tester.tap(find.textContaining(RegExp(r'^UX Report •')));
    await tester.pumpAndSettle();
    await tapText(tester, 'Mark as completed');
    await tapText(tester, 'Calendar');
    await manageClass(tester, 'Delete activity');
    await tapText(tester, 'Delete activity');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ShiftWiseApp(
        storage: disk.open(),
        now: plannerTestNow,
        accounts: signedInTestAccount(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('Dashboard'))).brightness,
      Brightness.dark,
    );
    expect(
      find.textContaining('Assignment due • Cybersecurity tutorial'),
      findsOneWidget,
    );
    await tapText(tester, 'Calendar');
    expect(find.text('UX Design'), findsNothing);
    expect(find.text('Retail'), findsWidgets);
    await tapText(tester, 'Tasks');
    expect(
      find.textContaining(RegExp(r'^UX Report .*Completed$')),
      findsOneWidget,
    );
    await tapText(tester, 'Home');
    await tapText(tester, 'Settings');
    final display = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Dark display'),
    );
    final reminders = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Assignment reminders'),
    );
    expect(display.value, isTrue);
    expect(reminders.value, isFalse);
    expect(find.widgetWithText(TextFormField, '32.5'), findsOneWidget);
  });

  testWidgets('Work calculator validates breaks and updates the summary', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openDashboard(tester);
    await tapText(tester, 'Work');
    await scrollTo(tester, 'Calculate earnings');
    await tapText(tester, 'Calculate earnings');

    final rate = find.widgetWithText(TextFormField, 'Hourly pay rate (AUD)');
    final unpaidBreak = find.widgetWithText(
      TextFormField,
      'Weekly unpaid break (minutes)',
    );
    await tester.enterText(rate, '-12');
    await tester.enterText(unpaidBreak, '1081');
    await tapText(tester, 'Calculate gross earnings');
    expect(find.text('Enter a valid non-negative hourly rate'), findsOneWidget);
    expect(
      find.text('Break cannot exceed scheduled work time'),
      findsOneWidget,
    );

    await tester.enterText(rate, '30');
    await tester.enterText(unpaidBreak, '90');
    await tapText(tester, 'Calculate gross earnings');
    expect(find.text('Earnings result'), findsOneWidget);
    expect(find.text('AUD \$495.00'), findsOneWidget);
    expect(find.text('Paid hours • 16.50'), findsOneWidget);
    await pressBack(tester);
    expect(find.text('Earnings calculator'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '30'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '90'), findsOneWidget);
    await pressBack(tester);
    expect(find.text('Estimated earnings • AUD \$495.00'), findsOneWidget);
  });

  testWidgets(
    'Shift changes update Home and Work immediately and survive restart',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final disk = TestPlannerStorage();
      await openDashboard(tester, disk: disk);
      await tapText(tester, '+ Add activity');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Study group',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Location'),
        'Library',
      );
      await tapText(tester, 'University class');
      await tester.tap(find.text('Work shift').last);
      await tester.pumpAndSettle();
      await scrollTo(tester, 'Save activity');
      await tester.tap(find.text('Save activity'));
      await tester.pumpAndSettle();
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('This week • 19 work hours'), findsOneWidget);
      expect(find.textContaining('Next shift • Study group'), findsOneWidget);
      expect(
        find.text('Estimated weekly earnings • AUD \$475.00'),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsNothing);

      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
      final card = find.ancestor(
        of: find.text('Study group'),
        matching: find.byType(ListTile),
      );
      expect(
        find.descendant(of: card, matching: find.text('Library')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Work shift')),
        findsOneWidget,
      );
      final manage = find.byTooltip('Manage Study group');
      await tester.ensureVisible(manage);
      await tester.pumpAndSettle();
      await tester.tap(manage);
      await tester.pumpAndSettle();
      await tapText(tester, 'Edit activity');
      await chooseTime(
        tester,
        'Start time',
        const TimeOfDay(hour: 8, minute: 0),
      );
      await tapText(tester, 'Save activity');
      await tapText(tester, 'Home');
      expect(find.text('This week • 20 work hours'), findsOneWidget);
      expect(
        find.text('Estimated weekly earnings • AUD \$500.00'),
        findsOneWidget,
      );
      await tapText(tester, 'Work');
      expect(find.text('Total hours • 20'), findsOneWidget);
      expect(find.text('Estimated earnings • AUD \$500.00'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await openDashboard(tester, disk: disk);
      expect(find.textContaining('Next shift • Study group'), findsOneWidget);
      expect(
        find.text('Estimated weekly earnings • AUD \$500.00'),
        findsOneWidget,
      );
      await tapText(tester, 'Calendar');
      await tester.ensureVisible(manage);
      await tester.pumpAndSettle();
      await tester.tap(manage);
      await tester.pumpAndSettle();
      await tapText(tester, 'Delete activity');
      await tapText(tester, 'Delete activity');
      await tapText(tester, 'Home');
      expect(find.textContaining('Next shift • Retail'), findsOneWidget);
      expect(find.text('This week • 18 work hours'), findsOneWidget);
      expect(
        find.text('Estimated weekly earnings • AUD \$450.00'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Calendar filters activities and changes weeks', (tester) async {
    await openCalendar(tester);
    await tapText(tester, 'Classes');
    expect(find.text('UX Design'), findsOneWidget);
    expect(find.text('Retail'), findsNothing);

    await tapText(tester, 'Work shifts');
    expect(find.text('UX Design'), findsNothing);
    expect(find.text('Retail'), findsWidgets);

    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    expect(find.text('No matching activities this week.'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    expect(find.text('Retail'), findsWidgets);
  });

  testWidgets('Editing keeps the time slot and replaces the original', (
    tester,
  ) async {
    await openCalendar(tester);
    await manageClass(tester, 'Edit activity');
    expect(find.widgetWithText(TextFormField, 'UX Design'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Design studio',
    );
    await scrollTo(tester, 'Save activity');
    await tapText(tester, 'Save activity');
    expect(find.text('Design studio'), findsOneWidget);
    expect(find.text('UX Design'), findsNothing);
    await tapText(tester, 'Home');
    expect(find.textContaining('Next class • Design studio'), findsOneWidget);
  });

  testWidgets('Deleting requires confirmation', (tester) async {
    await openCalendar(tester);
    await manageClass(tester, 'Delete activity');
    expect(find.text('Delete activity?'), findsOneWidget);
    await tapText(tester, 'Cancel');
    expect(find.text('UX Design'), findsOneWidget);
    await manageClass(tester, 'Delete activity');
    await tapText(tester, 'Delete activity');
    expect(find.text('UX Design'), findsNothing);
    await tapText(tester, 'Home');
    expect(find.textContaining('Next class • Tutorial'), findsOneWidget);
  });

  testWidgets('Activity form validates required fields and equal times', (
    tester,
  ) async {
    await openCalendar(tester);
    await tapText(tester, '+ Add activity');
    await chooseTime(tester, 'End time', const TimeOfDay(hour: 9, minute: 0));
    await scrollTo(tester, 'Save activity');
    await tapText(tester, 'Save activity');
    expect(find.text('Enter a title'), findsOneWidget);
    expect(find.text('Enter a location'), findsOneWidget);
    expect(find.text('End time must be after start time.'), findsOneWidget);
  });

  testWidgets('Overlapping work shift can be adjusted or saved anyway', (
    tester,
  ) async {
    await openCalendar(tester);
    await manageClass(tester, 'Edit activity');
    await chooseTime(tester, 'End time', const TimeOfDay(hour: 12, minute: 0));
    await scrollTo(tester, 'Save activity');
    await tapText(tester, 'Save activity');

    await tester.ensureVisible(find.text('+ Add activity'));
    await tester.pumpAndSettle();
    await tapText(tester, '+ Add activity');
    await fillWorkShift(tester);
    await chooseTime(
      tester,
      'Start time',
      const TimeOfDay(hour: 11, minute: 0),
    );
    await chooseTime(tester, 'End time', const TimeOfDay(hour: 15, minute: 0));
    await tapText(tester, 'Check schedule conflict');
    expect(find.text('Schedule conflict'), findsOneWidget);
    expect(find.text('Save anyway'), findsNothing);
    await tapText(tester, 'Change time');
    await scrollTo(tester, 'Save activity');
    await tapText(tester, 'Save activity');
    final dialog = find.byType(AlertDialog);
    for (final label in [
      'Schedule conflict',
      'UX Design',
      'Wednesday, December 9, 2026',
      '10:00 AM – 12:00 PM',
    ]) {
      expect(
        find.descendant(of: dialog, matching: find.text(label)),
        findsOneWidget,
      );
    }
    await tapText(tester, 'Change time');
    expect(dialog, findsNothing);
    expect(find.widgetWithText(TextFormField, 'Library shift'), findsOneWidget);
    await tapText(tester, 'Save activity');
    await tapText(tester, 'Save anyway');
    expect(find.text('Library shift'), findsOneWidget);
  });

  testWidgets('The same time on a different date saves without a warning', (
    tester,
  ) async {
    await openCalendar(tester);
    await tapText(tester, '+ Add activity');
    await fillWorkShift(tester);
    await tester.tap(find.textContaining('Date •'));
    await tester.pumpAndSettle();
    final picker = tester.element(find.byType(DatePickerDialog));
    Navigator.of(picker).pop(DateUtils.addDaysToDate(plannerTestNow(), 1));
    await tester.pumpAndSettle();
    await chooseTime(
      tester,
      'Start time',
      const TimeOfDay(hour: 10, minute: 0),
    );
    await chooseTime(tester, 'End time', const TimeOfDay(hour: 11, minute: 0));
    await scrollTo(tester, 'Save activity');
    await tapText(tester, 'Save activity');
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Library shift'), findsOneWidget);
  });

  testWidgets(
    'Editing into a work shift shows a conflict and keeps the original',
    (tester) async {
      await openCalendar(tester);
      await manageClass(tester, 'Edit activity');
      await chooseTime(
        tester,
        'Start time',
        const TimeOfDay(hour: 15, minute: 0),
      );
      await chooseTime(
        tester,
        'End time',
        const TimeOfDay(hour: 17, minute: 0),
      );
      await scrollTo(tester, 'Save activity');
      await tapText(tester, 'Save activity');
      expect(find.text('Schedule conflict'), findsOneWidget);
      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(of: dialog, matching: find.text('Retail')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('UX Design')),
        findsNothing,
      );
      await tapText(tester, 'Change time');
      expect(find.text('Edit activity'), findsOneWidget);
      await tapText(tester, 'Calendar');
      final card = find.ancestor(
        of: find.text('UX Design'),
        matching: find.byType(ListTile),
      );
      expect(
        find.descendant(of: card, matching: find.textContaining('10:00')),
        findsOneWidget,
      );
    },
  );
}

Future<void> fillWorkShift(WidgetTester tester) async {
  await tapText(tester, 'University class');
  await tester.tap(find.text('Work shift').last);
  await tester.pumpAndSettle();
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Title'),
    'Library shift',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Location'),
    'Library',
  );
}

Future<void> openCalendar(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await openDashboard(tester);
  await tapText(tester, 'Calendar');
}

Future<void> manageClass(WidgetTester tester, String action) async {
  await scrollTo(tester, 'UX Design');
  await tester.tap(find.byTooltip('Manage UX Design'));
  await tester.pumpAndSettle();
  await tapText(tester, action);
}

Future<void> chooseTime(
  WidgetTester tester,
  String label,
  TimeOfDay time,
) async {
  await tester.tap(find.textContaining(label));
  await tester.pumpAndSettle();
  Navigator.of(tester.element(find.byType(TimePickerDialog))).pop(time);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> openDashboard(
  WidgetTester tester, {
  TestPlannerStorage? disk,
}) async {
  final storage = disk ?? TestPlannerStorage();
  storage.contents ??= samplePlanner.encode();
  await tester.pumpWidget(
    ShiftWiseApp(
      storage: storage.open(),
      now: plannerTestNow,
      accounts: signedInTestAccount(),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text('Dashboard'), findsOneWidget);
}

Future<void> scrollTo(WidgetTester tester, String label) async {
  await tester.scrollUntilVisible(
    find.text(label),
    200,
    scrollable: find
        .descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void setPhoneSize(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 800);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void expectNavigation() {
  final navigation = find.byType(NavigationBar);
  for (final label in ['Home', 'Calendar', 'Tasks', 'Work']) {
    expect(
      find.descendant(of: navigation, matching: find.text(label)).hitTestable(),
      findsOneWidget,
    );
  }
}
