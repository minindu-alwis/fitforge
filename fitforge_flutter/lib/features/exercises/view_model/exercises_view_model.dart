import '../../../core/data/app_database.dart';
import '../../../core/models/enums.dart';
import '../../../core/viewmodel/base_view_model.dart';
import '../data/exercise.dart';
import '../data/exercise_repository.dart';

class ExercisesViewModel extends BaseViewModel {
  ExercisesViewModel({required this.repository, required AppDatabase db}) {
    reloadOn(db, {AppDatabase.tExercises}, load);
  }

  final ExerciseRepository repository;
  List<Exercise> exercises = const [];
  String query = '';
  Muscle? muscle;
  bool customOnly = false;

  Future<void> load() => guard(() async {
        exercises = await repository.getAll(query: query, muscle: muscle, customOnly: customOnly);
      }, showLoading: exercises.isEmpty);

  Future<void> search(String q) {
    query = q;
    return load();
  }

  Future<void> filterMuscle(Muscle? m) {
    muscle = muscle == m ? null : m;
    return load();
  }

  Future<void> toggleCustomOnly() {
    customOnly = !customOnly;
    return load();
  }

  /// Returns an error message for the name field, or null if the save worked.
  Future<String?> saveCustom({
    Exercise? existing,
    required String name,
    required Muscle muscle,
    required Equipment equipment,
    String instructions = '',
  }) async {
    if (await repository.nameExists(name, exceptId: existing?.id)) {
      return 'An exercise with this name already exists';
    }
    await guard(
      () => repository.saveCustom(id: existing?.id, name: name, muscle: muscle, equipment: equipment, instructions: instructions),
      showLoading: false,
    );
    return error;
  }

  Future<void> delete(Exercise e) => guard(() => repository.deleteCustom(e), showLoading: false);
}
