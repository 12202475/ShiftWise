import 'package:material_ui/material_ui.dart';

import '../models/planner_settings.dart';
import '../models/work_earnings.dart';
import '../services/demo_accounts.dart';
import '../widgets/planner_widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.user,
    required this.onSave,
    required this.onLogout,
  });

  final PlannerSettings settings;
  final LocalUser user;
  final Future<void> Function(PlannerSettings) onSave;
  final Future<void> Function() onLogout;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final formKey = GlobalKey<FormState>();
  late final rateController = TextEditingController(
    text: widget.settings.hourlyRate.toString(),
  );
  late bool assignmentReminders = widget.settings.assignmentReminders;
  late bool shiftReminders = widget.settings.shiftReminders;
  late bool darkMode = widget.settings.darkMode;
  bool saving = false;
  bool signingOut = false;

  @override
  void dispose() {
    rateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: PlannerPage(
        title: 'Settings',
        subtitle: 'Manage your preferences',
        children: [
          sectionHeading(context, 'Work preferences'),
          TextFormField(
            controller: rateController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Hourly pay rate',
              prefixText: '\$',
              suffixText: '/hour',
            ),
            validator: (value) {
              final rate = double.tryParse(value ?? '');
              return EarningsEstimate.isValidHourlyRate(rate)
                  ? null
                  : 'Enter a valid hourly rate';
            },
          ),
          sectionHeading(context, 'Notifications'),
          SwitchListTile(
            title: const Text('Assignment reminders'),
            value: assignmentReminders,
            onChanged: (value) => setState(() => assignmentReminders = value),
          ),
          SwitchListTile(
            title: const Text('Shift reminders'),
            value: shiftReminders,
            onChanged: (value) => setState(() => shiftReminders = value),
          ),
          sectionHeading(context, 'Application preferences'),
          SwitchListTile(
            title: const Text('Dark display'),
            value: darkMode,
            onChanged: (value) => setState(() => darkMode = value),
          ),
          PlannerButton(
            label: saving ? 'Saving settings…' : 'Save settings',
            onPressed: saving ? null : save,
          ),
          sectionHeading(context, 'Account'),
          PlannerCard(widget.user.name, icon: Icons.person_outline),
          PlannerCard(widget.user.email, icon: Icons.email_outlined),
          OutlinedButton(
            onPressed: saving || signingOut ? null : confirmLogout,
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  Widget sectionHeading(BuildContext context, String label) => Semantics(
    header: true,
    child: Text(label, style: Theme.of(context).textTheme.titleMedium),
  );

  Future<void> confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('Your planner will stay saved on this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm logout'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => signingOut = true);
    try {
      await widget.onLogout();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not log out. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => signingOut = false);
    }
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => saving = true);
    await widget.onSave(
      PlannerSettings(
        hourlyRate: double.parse(rateController.text),
        assignmentReminders: assignmentReminders,
        shiftReminders: shiftReminders,
        darkMode: darkMode,
      ),
    );
    if (mounted) setState(() => saving = false);
  }
}
