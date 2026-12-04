import '../../../core/models/enums.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/viewmodel/base_view_model.dart';
import '../../auth/data/app_user.dart';
import '../data/ai_coach_repository.dart';

/// The AI coach form and its result. Generation needs the internet (Gemini runs on the server);
/// everything you do with the result afterwards (edit, save, train) works offline.
class AiCoachViewModel extends BaseViewModel {
  AiCoachViewModel({required this.repository, required this.connectivity, UserProfile? profile}) {
    if (profile != null) {
      goal = profile.goal;
      experience = profile.experience;
      daysPerWeek = profile.weeklyTarget.clamp(2, 6);
      equipment = {...profile.equipment};
    }
    connectivity.addListener(notify);
  }

  final AiCoachRepository repository;
  final ConnectivityService connectivity;

  Goal goal = Goal.hypertrophy;
  Experience experience = Experience.beginner;
  int daysPerWeek = 3;
  int minutesPerSession = 45;
  Set<Equipment> equipment = {Equipment.dumbbell, Equipment.bodyweight};
  String focus = '';
  String limitations = '';

  AiPlanDraft? draft;
  String? errorCode;

  bool get online => connectivity.isOnline;
  bool get canGenerate => online && equipment.isNotEmpty && !loading;

  void setGoal(Goal g) {
    goal = g;
    notify();
  }

  void setExperience(Experience e) {
    experience = e;
    notify();
  }

  void setDays(int d) {
    daysPerWeek = d;
    notify();
  }

  void setMinutes(int m) {
    minutesPerSession = m;
    notify();
  }

  void toggleEquipment(Equipment e) {
    equipment.contains(e) ? equipment.remove(e) : equipment.add(e);
    notify();
  }

  Future<void> generate() async {
    if (!online) {
      error = 'You are offline. The AI coach needs the internet; your saved plans still work offline.';
      return;
    }
    if (equipment.isEmpty) {
      error = 'Choose at least one type of equipment.';
      return;
    }
    if (focus.length > 200 || limitations.length > 200) {
      error = 'Keep the focus and limitations under 200 characters each.';
      return;
    }
    draft = null;
    errorCode = null;
    loading = true;
    error = null;
    try {
      draft = await repository.generate(AiPlanRequest(
        goal: goal,
        experience: experience,
        daysPerWeek: daysPerWeek,
        minutesPerSession: minutesPerSession,
        equipment: equipment.toList(),
        focus: focus,
        limitations: limitations,
      ));
    } on ApiException catch (e) {
      errorCode = e.code;
      error = e.message;
    } finally {
      loading = false;
    }
  }

  void clearDraft() {
    draft = null;
    notify();
  }

  @override
  void dispose() {
    connectivity.removeListener(notify);
    super.dispose();
  }
}
