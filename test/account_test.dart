import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shiftwise/main.dart';
import 'package:shiftwise/services/demo_accounts.dart';

import 'test_planner_storage.dart';

void main() {
  testWidgets('Welcome routes, Back and account form validation', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    await openApp(tester, AccountDisk(), TestPlannerStorage());
    expect(find.text('Welcome'), findsOneWidget);
    await tap(tester, 'Login');
    await tap(tester, 'Login');
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isFalse,
    );
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isTrue,
    );
    await tap(tester, 'New to ShiftWise? Register');
    await fill(tester, 'Password', 'short');
    await fill(tester, 'Confirm password', 'different');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tap(tester, 'Create Account');
    expect(find.text('Enter your full name'), findsOneWidget);
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(find.text('Passwords must match'), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Welcome'), findsOneWidget);

    await tap(tester, 'Get Started');
    await tap(tester, 'Already have an account? Login');
    await fill(tester, 'Email address', 'alex@example.com');
    await fill(tester, 'Password', 'test-password');
    await tap(tester, 'Login');
    expect(
      find.text('No account exists on this device. Create an account first.'),
      findsOneWidget,
    );
  });

  testWidgets('Register, restore session, confirm logout and log back in', (
    tester,
  ) async {
    final accountDisk = AccountDisk();
    final plannerDisk = TestPlannerStorage()..contents = samplePlanner.encode();
    const secret = 'a-demo-password';
    await openApp(tester, accountDisk, plannerDisk);
    expect(find.text('Welcome'), findsOneWidget);
    await tap(tester, 'Get Started');
    await fill(tester, 'Full name', 'Alex Student');
    await fill(tester, 'Email address', 'ALEX@example.com');
    await fill(tester, 'Password', secret);
    await fill(tester, 'Confirm password', secret);
    await tap(tester, 'Create Account');
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Hi, Alex'), findsOneWidget);
    expect(find.textContaining('Next class • UX Design'), findsOneWidget);
    expect(accountDisk.contents, isNot(contains(secret)));
    final stored = jsonDecode(accountDisk.contents!) as Map<String, dynamic>;
    expect(base64Decode(stored['salt'] as String), hasLength(16));
    expect(base64Decode(stored['hash'] as String), hasLength(32));
    expect(
      Navigator.of(tester.element(find.text('Dashboard'))).canPop(),
      isFalse,
    );

    await restart(tester, accountDisk, plannerDisk);
    expect(find.text('Hi, Alex'), findsOneWidget);
    await tap(tester, 'Settings');
    expect(find.text('Alex Student'), findsOneWidget);
    expect(find.text('alex@example.com'), findsOneWidget);
    await tap(tester, 'Logout');
    await tap(tester, 'Cancel');
    expect(find.text('Settings'), findsOneWidget);
    await tap(tester, 'Logout');
    await tap(tester, 'Confirm logout');
    expect(find.text('Welcome'), findsOneWidget);

    await restart(tester, accountDisk, plannerDisk);
    expect(find.text('Welcome'), findsOneWidget);
    await tap(tester, 'Get Started');
    await fill(tester, 'Full name', 'Another Student');
    await fill(tester, 'Email address', 'another@example.com');
    await fill(tester, 'Password', secret);
    await fill(tester, 'Confirm password', secret);
    await tap(tester, 'Create Account');
    expect(
      find.text('This device already has a demo account. Log in to continue.'),
      findsOneWidget,
    );
    await tap(tester, 'Already have an account? Login');
    await fill(tester, 'Email address', 'alex@example.com');
    await fill(tester, 'Password', 'wrong-password');
    await tap(tester, 'Login');
    expect(find.text('The email or password is incorrect.'), findsOneWidget);
    await fill(tester, 'Password', secret);
    await tap(tester, 'Login');
    expect(find.text('Hi, Alex'), findsOneWidget);
    expect(find.textContaining('Next class • UX Design'), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.text('Dashboard'))).canPop(),
      isFalse,
    );
  });
}

class AccountDisk {
  String? contents;

  DemoAccounts open() => DemoAccounts(
    read: () async => contents,
    write: (value) async => contents = value,
  );
}

Future<void> openApp(
  WidgetTester tester,
  AccountDisk account,
  TestPlannerStorage planner,
) async {
  await tester.pumpWidget(
    ShiftWiseApp(
      accounts: account.open(),
      storage: planner.open(),
      now: plannerTestNow,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> restart(
  WidgetTester tester,
  AccountDisk account,
  TestPlannerStorage planner,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await openApp(tester, account, planner);
}

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> fill(WidgetTester tester, String label, String value) async {
  final input = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(input);
  await tester.enterText(input, value);
}
