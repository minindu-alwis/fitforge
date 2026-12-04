import '../../../core/data/app_database.dart';
import '../../../core/models/enums.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/viewmodel/base_view_model.dart';
import '../../history/data/session_repository.dart';
import '../../history/data/workout_session.dart';
import '../../plans/data/plan.dart';
import '../../plans/data/plan_repository.dart';
import 'workout_stats.dart';

class DashboardViewModel extends BaseViewModel {
  DashboardViewModel({required this.sessions, required this.plans, required AppDatabase db}) {
    reloadOn(db, {AppDatabase.tSessions, AppDatabase.tPlans}, load);
  }

  final SessionRepository sessions;
  final PlanRepository plans;

  int weeklyTarget = 3;
  List<WorkoutSession> _recent = const [];
  Plan? activePlan;
  WorkoutSession? activeWorkout;
  Muscle? selectedMuscle;

  List<WorkoutSession> get recent => _recent;

  // ---------- derived numbers ----------
  List<WorkoutSession> get thisWeek {
    final start = Fmt.startOfWeek(DateTime.now());
    return WorkoutStats.inRange(_recent, start, start.add(const Duration(days: 7)));
  }

  List<WorkoutSession> get last7Days {
    final now = DateTime.now();
    return WorkoutStats.inRange(_recent, Fmt.dateOnly(now).subtract(const Duration(days: 6)), now.add(const Duration(days: 1)));
  }

  int get sessionsThisWeek => thisWeek.length;
  double get volumeThisWeek => thisWeek.fold(0, (s, w) => s + w.totalVolumeKg);
  int get setsThisWeek => thisWeek.fold(0, (s, w) => s + w.completedSets.length);
  Duration get timeThisWeek => thisWeek.fold(Duration.zero, (s, w) => s + w.duration);
  List<bool> get daysTrained => WorkoutStats.daysTrainedThisWeek(_recent);
  int get weekStreak => WorkoutStats.weekStreak(_recent, weeklyTarget);
  Map<Muscle, int> get muscleSets => WorkoutStats.setsPerMuscle(last7Days);
  List<double> get weeklyVolume => WorkoutStats.weeklyVolume(_recent);
  List<PersonalRecord> get records => WorkoutStats.personalRecords(_recent);
  bool get hasData => _recent.isNotEmpty;

  /// The next day of the active plan: the day after the one used most recently.
  PlanDay? get nextPlanDay {
    final plan = activePlan;
    if (plan == null || plan.days.isEmpty) return null;
    final lastForPlan = _recent.where((s) => s.planId == plan.id && s.planDayId != null).firstOrNull;
    if (lastForPlan == null) return plan.days.first;
    final index = plan.days.indexWhere((d) => d.id == lastForPlan.planDayId);
    return plan.days[(index + 1) % plan.days.length];
  }

  Future<void> load() => guard(() async {
        final since = Fmt.startOfWeek(DateTime.now()).subtract(const Duration(days: 7 * 52));
        _recent = await sessions.getAll(from: since);
        activePlan = await plans.getActive();
        activeWorkout = await sessions.loadActive();
      }, showLoading: _recent.isEmpty);

  void selectMuscle(Muscle? m) {
    selectedMuscle = selectedMuscle == m ? null : m;
    notify();
  }
}
