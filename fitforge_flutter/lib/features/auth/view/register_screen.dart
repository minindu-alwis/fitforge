import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/enums.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../data/app_user.dart';
import '../view_model/auth_view_model.dart';

/// Registration also asks for the training goal and weekly target, so the dashboard and the AI
/// coach are personalised from the first launch.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  bool _submitted = false; // after the first attempt, re-check fields as the user types
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  Goal _goal = Goal.hypertrophy;
  Experience _experience = Experience.beginner;
  int _weeklyTarget = 3;
  bool _obscure = true;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _submitted = true);
    if (!_form.currentState!.validate()) return;
    final ok = await context.read<AuthViewModel>().register(
          name: _name.text,
          email: _email.text,
          password: _password.text,
          profile: UserProfile(goal: _goal, experience: _experience, weeklyTarget: _weeklyTarget),
        );
    if (ok && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AuthViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: Form(
          key: _form,
          autovalidateMode: _submitted ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            children: [
              TextFormField(
                key: const Key('register-name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: 'Full name', prefixIcon: const Icon(Icons.person_outline), errorText: vm.fieldErrors['name']),
                validator: (v) => Validators.name(v),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('register-email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: 'Email', prefixIcon: const Icon(Icons.mail_outline), errorText: vm.fieldErrors['email']),
                validator: Validators.email,
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('register-password'),
                controller: _password,
                obscureText: _obscure,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: 'At least 8 characters with a letter and a number',
                  prefixIcon: const Icon(Icons.lock_outline),
                  errorText: vm.fieldErrors['password'],
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: Validators.password,
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('register-confirm'),
                controller: _confirm,
                obscureText: _obscure,
                decoration: const InputDecoration(labelText: 'Confirm password', prefixIcon: Icon(Icons.lock_reset)),
                validator: (v) => Validators.confirm(v, _password.text),
              ),
              const SectionHeader('Your training'),
              DropdownButtonFormField<Goal>(
                isExpanded: true,
                initialValue: _goal,
                decoration: const InputDecoration(labelText: 'Main goal', prefixIcon: Icon(Icons.flag_outlined)),
                items: [for (final g in Goal.values) DropdownMenuItem(value: g, child: Text(g.label))],
                onChanged: (g) => setState(() => _goal = g!),
              ),
              const SizedBox(height: 14),
              SegmentedButton<Experience>(
                segments: [for (final e in Experience.values) ButtonSegment(value: e, label: Text(e.label))],
                selected: {_experience},
                onSelectionChanged: (s) => setState(() => _experience = s.first),
              ),
              const SizedBox(height: 18),
              Text('Workouts per week: $_weeklyTarget', style: Theme.of(context).textTheme.bodyLarge),
              Slider(
                value: _weeklyTarget.toDouble(),
                min: 1,
                max: 7,
                divisions: 6,
                label: '$_weeklyTarget',
                onChanged: (v) => setState(() => _weeklyTarget = v.round()),
              ),
              if (vm.error != null) ...[const SizedBox(height: 8), MessageBanner(message: vm.error!)],
              if (vm.slowServer) ...[
                const SizedBox(height: 16),
                const MessageBanner(
                  key: Key('server-waking'),
                  isError: false,
                  icon: Icons.hourglass_top,
                  message: 'Connecting to the server is taking longer than usual. Please wait, this can take up to a minute.',
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('register-submit'),
                onPressed: vm.loading ? null : _submit,
                child: vm.loading
                    ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Text('Create account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
