import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shiftwise/main.dart' show ShiftWiseApp;
import 'package:shiftwise/models/assignment.dart';

import 'test_planner_storage.dart';

void main() {
  test('A deadline stays due today throughout the calendar day', () {
    final assignment = Assignment(
      title: 'Report',
      dueDate: DateTime(2026, 12, 9),
      priority: AssignmentPriority.high,
    );
    expect(
      assignment.statusOn(DateTime(2026, 12, 8)),
      AssignmentStatus.upcoming,
    );
    expect(
      assignment.statusOn(DateTime(2026, 12, 9, 23, 59)),
      AssignmentStatus.dueToday,
    );
    expect(
      assignment.statusOn(DateTime(2026, 12, 10)),
      AssignmentStatus.overdue,
    );
    expect(
      assignment.markCompleted().statusOn(DateTime(2026, 12, 10)),
      AssignmentStatus.completed,
    );
  });

  testWidgets(
    'Create validates input and links an overdue assignment to Home',
    (tester) async {
      await openAssignments(tester);
      await tap(tester, find.text('+ Add assignment'));
      await tap(tester, find.text('Save assignment'));
      expect(find.text('Enter a title'), findsOneWidget);
      expect(find.text('Select a due date'), findsOneWidget);

      await fill(tester, 'Title', '  Database report  ');
      await fill(tester, 'Subject (optional)', 'ICT725');
      await fill(tester, 'Notes (optional)', 'Check references');
      await tap(tester, find.text('Choose due date'));
      final date = DateUtils.addDaysToDate(plannerTestNow(), -1);
      Navigator.of(tester.element(find.byType(DatePickerDialog))).pop(date);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Medium'));
      await tap(tester, find.text('High').last);
      await tap(tester, find.text('Save assignment'));
      expect(find.text('Database report'), findsOneWidget);
      expect(find.text('Subject • ICT725'), findsOneWidget);
      expect(find.text('Status • Overdue'), findsOneWidget);
      expect(find.text('Priority • High'), findsOneWidget);
      expect(find.text('Notes\nCheck references'), findsOneWidget);

      await tap(tester, find.text('Home'));
      final deadline = find.textContaining(
        'Assignment overdue • Database report',
      );
      expect(deadline, findsOneWidget);
      expect(
        find.text('Assignments • 3 pending • 0 completed'),
        findsOneWidget,
      );
      await tap(tester, deadline);
      expect(find.text('Assignment details'), findsOneWidget);
    },
  );

  testWidgets('Edit updates the existing entry and dashboard deadline', (
    tester,
  ) async {
    await openAssignments(tester);
    await openReport(tester);
    await tap(tester, find.text('Edit assignment'));
    expect(find.widgetWithText(TextFormField, 'UX Report'), findsOneWidget);
    await fill(tester, 'Title', 'Revised UX Report');
    await tap(tester, find.text('Save assignment'));
    expect(find.text('Revised UX Report'), findsOneWidget);
    await tap(tester, find.text('Back to assignments'));
    expect(find.textContaining('Revised UX Report •'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^UX Report •')), findsNothing);
    await tap(tester, find.text('Home'));
    expect(find.textContaining('Assignment due • UX Report'), findsNothing);
    expect(
      find.textContaining('Assignment due • Revised UX Report'),
      findsOneWidget,
    );
  });

  testWidgets('Delete requires confirmation and updates Home', (tester) async {
    await openAssignments(tester);
    await openReport(tester);
    await tap(tester, find.text('Delete assignment'));
    expect(find.text('Delete assignment?'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    expect(find.text('UX Report'), findsOneWidget);
    await tap(tester, find.text('Delete assignment'));
    await tap(tester, find.text('Delete'));
    expect(find.textContaining('UX Report'), findsNothing);
    await tap(tester, find.text('Home'));
    expect(find.text('Assignments • 1 pending • 0 completed'), findsOneWidget);
    expect(find.textContaining('Assignment due • UX Report'), findsNothing);
    expect(
      find.textContaining('Assignment due • Cybersecurity tutorial'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Completion moves the entry to Completed and clears its deadline from Home',
    (tester) async {
      await openAssignments(tester);
      expect(find.text('No completed assignments.'), findsOneWidget);
      await openReport(tester);
      await tap(tester, find.text('Mark as completed'));
      expect(find.text('Assignment completed'), findsOneWidget);
      await tap(tester, find.text('Back to assignments'));
      final completed = find.textContaining(RegExp(r'^UX Report .*Completed$'));
      expect(completed, findsOneWidget);
      expect(
        tester.getTopLeft(completed).dy,
        greaterThan(tester.getTopLeft(find.text('Completed')).dy),
      );
      expect(
        find.textContaining(RegExp(r'^UX Report .*Upcoming$')),
        findsNothing,
      );
      await tap(tester, find.text('Home'));
      expect(
        find.text('Assignments • 1 pending • 1 completed'),
        findsOneWidget,
      );
      expect(find.textContaining('Assignment due • UX Report'), findsNothing);
      expect(
        find.textContaining('Assignment due • Cybersecurity tutorial'),
        findsOneWidget,
      );
    },
  );
}

Future<void> openAssignments(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 800);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final disk = TestPlannerStorage()..contents = samplePlanner.encode();
  await tester.pumpWidget(
    ShiftWiseApp(
      storage: disk.open(),
      now: plannerTestNow,
      accounts: signedInTestAccount(),
    ),
  );
  await tester.pumpAndSettle();
  await tap(tester, find.text('Tasks'));
}

Future<void> openReport(WidgetTester tester) =>
    tap(tester, find.textContaining(RegExp(r'^UX Report •')));

Future<void> fill(WidgetTester tester, String label, String text) =>
    tester.enterText(find.widgetWithText(TextFormField, label), text);

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
