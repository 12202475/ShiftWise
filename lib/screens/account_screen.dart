import 'package:material_ui/material_ui.dart';

import '../services/demo_accounts.dart';
import '../widgets/planner_widgets.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.accounts,
    required this.register,
    required this.onAuthenticated,
  });

  final DemoAccounts accounts;
  final bool register;
  final VoidCallback onAuthenticated;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  late bool registering = widget.register;
  bool obscurePassword = true;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    for (final controller in [name, email, password, confirmation]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(),
        body: Form(
          key: form,
          child: PlannerPage(
            title: registering ? 'Create your account' : 'Login',
            subtitle: 'Your demo account is stored on this device.',
            children: [
              if (registering)
                TextFormField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  decoration: fieldDecoration('Full name'),
                  validator: (value) =>
                      value!.trim().isEmpty ? 'Enter your full name' : null,
                ),
              TextFormField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: fieldDecoration('Email address'),
                validator: (value) =>
                    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                        .hasMatch(value!.trim())
                    ? null
                    : 'Enter a valid email address',
              ),
              TextFormField(
                controller: password,
                obscureText: obscurePassword,
                autocorrect: false,
                enableSuggestions: false,
                decoration: fieldDecoration('Password').copyWith(
                  suffixIcon: IconButton(
                    tooltip: obscurePassword
                        ? 'Show password'
                        : 'Hide password',
                    icon: Icon(
                      obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => obscurePassword = !obscurePassword),
                  ),
                ),
                validator: (value) {
                  if (value!.trim().isEmpty) return 'Enter your password';
                  if (registering && value.length < 8) {
                    return 'Use at least 8 characters';
                  }
                  return null;
                },
              ),
              if (registering)
                TextFormField(
                  controller: confirmation,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: fieldDecoration('Confirm password'),
                  validator: (value) =>
                      value == password.text && value!.isNotEmpty
                      ? null
                      : 'Passwords must match',
                ),
              if (error case final message?)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              PlannerButton(
                label: busy
                    ? 'Please wait…'
                    : (registering ? 'Create Account' : 'Login'),
                onPressed: busy ? null : submit,
              ),
              TextButton(
                onPressed: busy ? null : switchForm,
                child: Text(
                  registering
                      ? 'Already have an account? Login'
                      : 'New to ShiftWise? Register',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration fieldDecoration(String label) =>
      InputDecoration(labelText: label, border: const OutlineInputBorder());

  void switchForm() {
    form.currentState!.reset();
    password.clear();
    confirmation.clear();
    setState(() {
      registering = !registering;
      obscurePassword = true;
      error = null;
    });
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() => error = null);
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      if (registering) {
        await widget.accounts.register(name.text, email.text, password.text);
      } else {
        await widget.accounts.login(email.text, password.text);
      }
    } catch (failure) {
      if (mounted) {
        setState(() {
          busy = false;
          error = failure is AccountError
              ? failure.message
              : 'Could not access your account. Please try again.';
        });
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onAuthenticated();
  }
}
