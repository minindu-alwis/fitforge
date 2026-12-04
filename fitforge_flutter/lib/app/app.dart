import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../features/auth/view/login_screen.dart';
import '../features/auth/view_model/auth_view_model.dart';
import 'dependencies.dart';
import 'home_shell.dart';

class FitForgeApp extends StatelessWidget {
  const FitForgeApp({super.key, required this.deps});

  final AppDependencies deps;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Long-lived services and repositories (one instance for the whole app).
        Provider.value(value: deps),
        Provider.value(value: deps.config),
        Provider.value(value: deps.db),
        Provider.value(value: deps.exercises),
        Provider.value(value: deps.plans),
        Provider.value(value: deps.sessions),
        Provider.value(value: deps.aiCoach),
        ChangeNotifierProvider.value(value: deps.connectivity),
        ChangeNotifierProvider.value(value: deps.sync),
        // App-wide state.
        ChangeNotifierProvider(create: (_) => AuthViewModel(repository: deps.auth, sync: deps.sync)..init()),
      ],
      child: MaterialApp(
        title: 'FitForge',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const _AuthGate(),
      ),
    );
  }
}

/// Shows the login flow or the main app depending on the auth state.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final status = context.select<AuthViewModel, AuthStatus>((vm) => vm.status);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: switch (status) {
        AuthStatus.unknown => const Scaffold(key: ValueKey('splash'), body: Center(child: CircularProgressIndicator())),
        AuthStatus.signedOut => const LoginScreen(key: ValueKey('login')),
        AuthStatus.signedIn => const HomeShell(key: ValueKey('home')),
      },
    );
  }
}
