import '../../../core/data/app_database.dart';
import '../../../core/viewmodel/base_view_model.dart';
import '../data/plan.dart';
import '../data/plan_repository.dart';

class PlansViewModel extends BaseViewModel {
  PlansViewModel({required this.repository, required AppDatabase db}) {
    reloadOn(db, {AppDatabase.tPlans}, load);
  }

  final PlanRepository repository;
  List<Plan> plans = const [];
  String query = '';

  Future<void> load() => guard(() async {
        plans = await repository.getAll(query: query);
      }, showLoading: plans.isEmpty);

  Future<void> search(String q) {
    query = q;
    return load();
  }

  /// Deletes and returns the plan so the screen can offer "Undo".
  Future<Plan?> delete(Plan plan) async {
    await guard(() => repository.delete(plan.id), showLoading: false);
    return error == null ? plan : null;
  }

  Future<void> undoDelete(Plan plan) => guard(() => repository.save(plan), showLoading: false);

  Future<Plan?> duplicate(Plan plan) => guard(() => repository.duplicate(plan), showLoading: false);

  Future<void> toggleActive(Plan plan) => guard(() => repository.setActive(plan, !plan.isActive), showLoading: false);
}
