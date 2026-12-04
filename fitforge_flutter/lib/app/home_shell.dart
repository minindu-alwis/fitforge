import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/data/app_database.dart';
import '../features/ai_coach/view/ai_coach_screen.dart';
import '../features/dashboard/view/dashboard_screen.dart';
import '../features/dashboard/view_model/dashboard_view_model.dart';
import '../features/exercises/view/exercise_form_sheet.dart';
import '../features/exercises/view/exercise_library_screen.dart';
import '../features/exercises/view_model/exercises_view_model.dart';
import '../features/history/view/history_screen.dart';
import '../features/history/view_model/history_view_model.dart';
import '../features/plans/view/plans_screen.dart';
import '../features/plans/view_model/plans_view_model.dart';
import 'dependencies.dart';
import 'navigation.dart';

/// Bottom navigation with five top-level destinations (Material guideline: 3 to 5).
/// IndexedStack keeps each tab's scroll position and state when switching tabs.
///
/// The floating action buttons live on this outer Scaffold (one per tab, or none), not on the tab
/// screens. Snackbars are shown by this Scaffold too, so it can move the button up above a
/// snackbar instead of the snackbar covering it.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  int _index = 0;

  void goTo(int index) {
    ScaffoldMessenger.of(context).clearSnackBars(); // an "Undo" for another tab makes no sense here
    setState(() => _index = index);
  }

  Widget? _fab(BuildContext context) => switch (_index) {
        1 => FloatingActionButton.extended(
            key: const Key('new-plan'),
            heroTag: 'fab-plans',
            onPressed: () => AppNav.planEditor(context),
            icon: const Icon(Icons.add),
            label: const Text('New plan'),
          ),
        4 => FloatingActionButton(
            heroTag: 'fab-library',
            tooltip: 'Create custom exercise',
            onPressed: () => showExerciseForm(context),
            child: const Icon(Icons.add),
          ),
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final deps = context.read<AppDependencies>();
    final db = context.read<AppDatabase>();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DashboardViewModel(sessions: deps.sessions, plans: deps.plans, db: db)..load()),
        ChangeNotifierProvider(create: (_) => PlansViewModel(repository: deps.plans, db: db)..load()),
        ChangeNotifierProvider(create: (_) => HistoryViewModel(repository: deps.sessions, db: db)..load()),
        ChangeNotifierProvider(create: (_) => ExercisesViewModel(repository: deps.exercises, db: db)..load()),
      ],
      child: Builder(
        builder: (context) => Scaffold(
          body: IndexedStack(
            index: _index,
            children: [
              DashboardScreen(onOpenTab: goTo),
              const PlansScreen(),
              const AiCoachScreen(),
              const HistoryScreen(),
              const ExerciseLibraryScreen(),
            ],
          ),
          floatingActionButton: _fab(context),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: goTo,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Today'),
              NavigationDestination(icon: Icon(Icons.event_note_outlined), selectedIcon: Icon(Icons.event_note), label: 'Plans'),
              NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), selectedIcon: Icon(Icons.auto_awesome), label: 'AI Coach'),
              NavigationDestination(icon: Icon(Icons.history), selectedIcon: Icon(Icons.history_rounded), label: 'History'),
              NavigationDestination(
                  icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Library'),
            ],
          ),
        ),
      ),
    );
  }
}
