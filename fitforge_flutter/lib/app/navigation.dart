import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/data/app_database.dart';
import '../features/exercises/data/exercise.dart';
import '../features/exercises/view/exercise_library_screen.dart';
import '../features/exercises/view_model/exercises_view_model.dart';
import '../features/history/data/workout_session.dart';
import '../features/history/view/session_detail_screen.dart';
import '../features/history/view_model/session_detail_view_model.dart';
import '../features/plans/data/plan.dart';
import '../features/plans/view/plan_detail_screen.dart';
import '../features/plans/view/plan_editor_screen.dart';
import '../features/plans/view_model/plan_editor_view_model.dart';
import '../features/profile/view/profile_screen.dart';
import '../features/workout/view/live_workout_screen.dart';
import '../features/workout/view_model/live_workout_view_model.dart';
import 'dependencies.dart';

/// All pushed (non-tab) routes in one place. Each route creates the view-model it needs and
/// disposes it when the route is popped, so screen state never leaks between visits.
class AppNav {
  AppNav._();

  static Future<T?> _push<T>(BuildContext context, Widget page, {bool fullscreen = false}) =>
      Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page, fullscreenDialog: fullscreen));

  static Future<Plan?> planEditor(BuildContext context, {Plan? plan, bool fromAi = false}) {
    final deps = context.read<AppDependencies>();
    return _push<Plan>(
      context,
      ChangeNotifierProvider(
        create: (_) => PlanEditorViewModel(repository: deps.plans, initial: plan, isNewFromAi: fromAi),
        child: const PlanEditorScreen(),
      ),
      fullscreen: true,
    );
  }

  static Future<void> planDetail(BuildContext context, String planId) => _push(context, PlanDetailScreen(planId: planId));

  /// Opens the exercise library in "pick" mode and returns the chosen exercises.
  static Future<List<Exercise>?> pickExercises(BuildContext context, {bool multiple = true}) {
    final deps = context.read<AppDependencies>();
    return _push<List<Exercise>>(
      context,
      ChangeNotifierProvider(
        create: (_) => ExercisesViewModel(repository: deps.exercises, db: context.read<AppDatabase>())..load(),
        child: ExerciseLibraryScreen(pickMode: true, multiple: multiple),
      ),
      fullscreen: true,
    );
  }

  static Future<WorkoutSession?> liveWorkout(BuildContext context, {Plan? plan, PlanDay? day, WorkoutSession? resume}) async {
    final deps = context.read<AppDependencies>();
    // Resuming: find the plan day again so targets and rest times come back too.
    if (resume != null && resume.planId != null && plan == null) {
      plan = await deps.plans.getById(resume.planId!);
      day = plan?.days.where((d) => d.id == resume.planDayId).firstOrNull;
    }
    if (!context.mounted) return null;
    return _push<WorkoutSession>(
      context,
      ChangeNotifierProvider(
        create: (_) => LiveWorkoutViewModel(repository: deps.sessions)..start(plan: plan, day: day, resume: resume),
        child: const LiveWorkoutScreen(),
      ),
      fullscreen: true,
    );
  }

  static Future<void> sessionDetail(BuildContext context, String sessionId) {
    final deps = context.read<AppDependencies>();
    return _push(
      context,
      ChangeNotifierProvider(
        create: (_) => SessionDetailViewModel(repository: deps.sessions, sessionId: sessionId, db: deps.db)..load(),
        child: const SessionDetailScreen(),
      ),
    );
  }

  static Future<void> profile(BuildContext context) => _push(context, const ProfileScreen());
}
