import 'package:uuid/uuid.dart';

import '../../../core/models/enums.dart';
import '../../../core/viewmodel/base_view_model.dart';
import '../../exercises/data/exercise.dart';
import '../data/plan.dart';
import '../data/plan_repository.dart';

/// Holds an editable copy of a plan. Nothing is written until [save] succeeds, so "Cancel"
/// really cancels. Used for new plans, existing plans and AI drafts.
class PlanEditorViewModel extends BaseViewModel {
  PlanEditorViewModel({required this.repository, Plan? initial, this.isNewFromAi = false})
      : isNew = initial == null || isNewFromAi,
        _plan = initial ?? _blank();

  final PlanRepository repository;
  final bool isNew;
  final bool isNewFromAi;
  Plan _plan;
  bool _dirty = false;
  String? nameError;
  String? daysError;
  final Map<String, String> dayErrors = {};

  static const _uuid = Uuid();

  static Plan _blank() {
    final now = DateTime.now().toUtc();
    return Plan(
      id: _uuid.v4(),
      name: '',
      days: [PlanDay(id: _uuid.v4(), name: 'Day 1')],
      createdAt: now,
      updatedAt: now,
    );
  }

  Plan get plan => _plan;
  bool get dirty => _dirty || isNewFromAi;

  void _update(Plan p) {
    _plan = p;
    _dirty = true;
    notify();
  }

  void setName(String v) {
    nameError = null;
    _update(_plan.copyWith(name: v));
  }

  void setGoal(Goal g) => _update(_plan.copyWith(goal: g));
  void setNotes(String v) => _update(_plan.copyWith(notes: v));
  void setActive(bool v) => _update(_plan.copyWith(isActive: v));

  // ---------- days ----------
  void addDay() {
    if (_plan.days.length >= 7) return;
    daysError = null;
    _update(_plan.copyWith(days: [..._plan.days, PlanDay(id: _uuid.v4(), name: 'Day ${_plan.days.length + 1}')]));
  }

  void renameDay(int index, String name, {String? focus}) {
    final days = [..._plan.days];
    days[index] = days[index].copyWith(name: name.trim(), focus: focus?.trim());
    _update(_plan.copyWith(days: days));
  }

  void removeDay(int index) {
    final days = [..._plan.days]..removeAt(index);
    _update(_plan.copyWith(days: days));
  }

  void moveDay(int from, int to) {
    final days = [..._plan.days];
    days.insert(to, days.removeAt(from));
    _update(_plan.copyWith(days: days));
  }

  // ---------- exercises within a day ----------
  void addExercises(int dayIndex, List<Exercise> picked) {
    final defaults = _defaultsFor(_plan.goal);
    final day = _plan.days[dayIndex];
    final added = picked.map((e) => PlanExercise(
          exerciseId: e.id,
          exerciseName: e.name,
          muscle: e.muscle,
          sets: defaults.$1,
          repsMin: defaults.$2,
          repsMax: defaults.$3,
          restSeconds: defaults.$4,
        ));
    dayErrors.remove(day.id);
    _replaceDay(dayIndex, day.copyWith(exercises: [...day.exercises, ...added].take(15).toList()));
  }

  void updateExercise(int dayIndex, int exIndex, PlanExercise value) {
    final day = _plan.days[dayIndex];
    final list = [...day.exercises]..[exIndex] = value;
    _replaceDay(dayIndex, day.copyWith(exercises: list));
  }

  void removeExercise(int dayIndex, int exIndex) {
    final day = _plan.days[dayIndex];
    _replaceDay(dayIndex, day.copyWith(exercises: [...day.exercises]..removeAt(exIndex)));
  }

  void moveExercise(int dayIndex, int from, int to) {
    final day = _plan.days[dayIndex];
    final list = [...day.exercises];
    list.insert(to, list.removeAt(from));
    _replaceDay(dayIndex, day.copyWith(exercises: list));
  }

  void _replaceDay(int index, PlanDay day) {
    final days = [..._plan.days]..[index] = day;
    _update(_plan.copyWith(days: days));
  }

  /// Sensible starting sets/reps/rest for the plan's goal: (sets, repsMin, repsMax, rest).
  static (int, int, int, int) _defaultsFor(Goal g) => switch (g) {
        Goal.strength => (5, 3, 6, 180),
        Goal.hypertrophy => (4, 8, 12, 90),
        Goal.fatLoss => (3, 12, 15, 45),
        Goal.endurance => (3, 15, 20, 30),
        Goal.generalFitness => (3, 8, 12, 75),
      };

  /// Checks the whole plan. Returns true when it can be saved.
  bool validate() {
    final name = _plan.name.trim();
    nameError = name.isEmpty
        ? 'Give your plan a name'
        : (name.length < 2 ? 'Use at least 2 characters' : (name.length > 60 ? 'Keep it under 60 characters' : null));
    daysError = _plan.days.isEmpty ? 'Add at least one training day' : null;
    dayErrors.clear();
    for (final d in _plan.days) {
      if (d.name.trim().isEmpty) {
        dayErrors[d.id] = 'Day name is required';
      } else if (d.exercises.isEmpty) {
        dayErrors[d.id] = 'Add at least one exercise';
      }
    }
    notify();
    return nameError == null && daysError == null && dayErrors.isEmpty;
  }

  Future<Plan?> save() async {
    if (!validate()) return null;
    final saved = await guard(() => repository.save(_plan.copyWith(name: _plan.name.trim(), notes: _plan.notes.trim())));
    if (saved != null) _dirty = false;
    return saved;
  }
}
