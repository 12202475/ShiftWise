import 'package:material_ui/material_ui.dart';

import 'models/planner_data.dart';
import 'screens/account_screen.dart';
import 'screens/planner_screen.dart';
import 'services/demo_accounts.dart';
import 'services/planner_storage.dart';
import 'widgets/planner_widgets.dart';

void main() => runApp(const ShiftWiseApp());

class ShiftWiseApp extends StatefulWidget {
  const ShiftWiseApp({
    super.key,
    this.storage,
    this.accounts,
    this.now = DateTime.now,
  });

  final PlannerStorage? storage;
  final DemoAccounts? accounts;
  final DateTime Function() now;

  @override
  State<ShiftWiseApp> createState() => _ShiftWiseAppState();
}

class _ShiftWiseAppState extends State<ShiftWiseApp> {
  LocalUser? user;
  bool darkMode = false;
  bool loading = true;
  bool loadFailed = false;
  PlannerData? savedData;
  late final storage = widget.storage ?? PlannerStorage.device();
  late final accounts = widget.accounts ?? DemoAccounts.device();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final restoredUser = await accounts.restore();
      final data = restoredUser == null ? null : await storage.load();
      if (!mounted) return;
      setState(() {
        savedData = data;
        darkMode = data?.settings.darkMode ?? false;
        user = restoredUser;
        loading = false;
        loadFailed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          loadFailed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ShiftWise',
      debugShowCheckedModeBanner: false,
      theme: plannerTheme(Brightness.light),
      darkTheme: plannerTheme(Brightness.dark),
      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
      home: buildHome(),
    );
  }

  Widget buildHome() {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (loadFailed) {
      return Scaffold(
        body: PlannerPage(
          title: 'Could not load ShiftWise',
          subtitle: 'Your planner could not be opened from local storage.',
          children: [
            PlannerButton(
              label: 'Try again',
              onPressed: () {
                setState(() => loading = true);
                load();
              },
            ),
          ],
        ),
      );
    }
    if (user case final currentUser?) {
      return PlannerScreen(
        initialData: savedData,
        user: currentUser,
        now: widget.now,
        onSave: storage.save,
        onLogout: logout,
        onDisplayChanged: (value) => setState(() => darkMode = value),
      );
    }
    return Scaffold(
      body: Builder(
        builder: (context) => PlannerPage(
          title: 'Welcome',
          subtitle: 'Plan your classes, shifts and assignments in one place.',
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Icon(
                Icons.calendar_month_outlined,
                size: 48,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            PlannerButton(
              label: 'Get Started',
              onPressed: () => openAccount(context, register: true),
            ),
            OutlinedButton(
              onPressed: () => openAccount(context, register: false),
              child: const Text('Login'),
            ),
          ],
        ),
      ),
    );
  }

  void openAccount(BuildContext context, {required bool register}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AccountScreen(
          accounts: accounts,
          register: register,
          onAuthenticated: () {
            setState(() => loading = true);
            load();
          },
        ),
      ),
    );
  }

  Future<void> logout() async {
    await accounts.logout();
    if (!mounted) return;
    setState(() {
      savedData = null;
      darkMode = false;
      user = null;
    });
  }
}
