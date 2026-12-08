import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../view_model/auth_view_model.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  bool _submitted = false; // after the first attempt, re-check fields as the user types
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _submitted = true);
    if (!_form.currentState!.validate()) return;
    await context.read<AuthViewModel>().login(_email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AuthViewModel>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                autovalidateMode: _submitted ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Logo(),
                      const SizedBox(height: 24),
                      Text('Welcome back', style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text('Log in to sync your plans and workouts.', style: TextStyle(color: scheme.onSurfaceVariant)),
                      const SizedBox(height: 28),
                      TextFormField(
                        key: const Key('login-email'),
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Email',
                          prefixIcon: const Icon(Icons.mail_outline),
                          errorText: vm.fieldErrors['email'],
                        ),
                        validator: Validators.email,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        key: const Key('login-password'),
                        controller: _password,
                        obscureText: _obscure,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _obscure ? 'Show password' : 'Hide password',
                            icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: Validators.loginPassword,
                      ),
                      if (vm.error != null) ...[
                        const SizedBox(height: 16),
                        MessageBanner(message: vm.error!),
                      ],
                      if (vm.slowServer) ...[
                        const SizedBox(height: 16),
                        const MessageBanner(
                          key: Key('server-waking'),
                          isError: false,
                          icon: Icons.hourglass_top,
                          message: 'Connecting to the server is taking longer than usual. Please wait, this can take up to a minute.',
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        key: const Key('login-submit'),
                        onPressed: vm.loading ? null : _submit,
                        child: vm.loading
                            ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                            : const Text('Log in'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: vm.loading
                            ? null
                            : () {
                                vm.clearError();
                                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen()));
                              },
                        child: const Text('Create an account'),
                      ),
                      // Only for testing against a local server; the release APK always uses the live API.
                      if (kDebugMode) ...[
                        const SizedBox(height: 20),
                        TextButton.icon(
                          onPressed: () => showServerDialog(context),
                          icon: const Icon(Icons.dns_outlined, size: 18),
                          label: const Text('Server settings'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [AppTheme.seed, Color(0xFFFF8A3D)]),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 32),
        ),
        const SizedBox(width: 12),
        Text('FitForge', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
      ]);
}

/// Debug builds only: points the app at another API server (for example a laptop on the same Wi-Fi).
Future<void> showServerDialog(BuildContext context) async {
  final config = context.read<AppConfig>();
  final controller = TextEditingController(text: config.baseUrl);
  final formKey = GlobalKey<FormState>();
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Server address'),
      content: Form(
        key: formKey,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Leave empty to use the default FitForge server.'),
          const SizedBox(height: 12),
          TextFormField(
            controller: controller,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'API base URL'),
            validator: Validators.serverUrl,
          ),
        ]),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await config.setBaseUrl(null);
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Reset'),
        ),
        FilledButton(
          onPressed: () async {
            if (!formKey.currentState!.validate()) return;
            await config.setBaseUrl(controller.text);
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
}
