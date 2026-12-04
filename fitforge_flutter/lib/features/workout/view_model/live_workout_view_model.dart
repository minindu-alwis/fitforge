import 'dart:async';

import 'package:uuid/uuid.dart';

import '../../../core/models/enums.dart';
import '../../../core/viewmodel/base_view_model.dart';
import '../../exercises/data/exercise.dart';
import '../../history/data/session_repository.dart';
import '../../history/data/workout_session.dart';
import '../../plans/data/plan.dart';

/// Runs a workout in progress. Works fully offline: the draft is saved on the phone after every
/// change, so closing the app (or the phone running out of battery) does not lose the workout.
/// Only when the user taps Finish is it stored as a session and queued for upload.
class LiveWorkoutViewModel extends BaseViewModel {
  LiveWorkoutViewModel({required this.repository});

  final SessionRepository repository;
  static const _uuid = Uuid();

  WorkoutSession? _session;
  final Map<String, PlanExercise> _targets = {};
  final Map<String, List<LoggedSet>> _previous = {};
  Timer? _ticker;
  Timer? _saveDebounce;

  WorkoutSession get session => _session!;
  bool get started => _session != null;
  Duration get elapsed => DateTime.now().difference(session.startedAt);
  PlanExercise? targetFor(String exerciseId) => _targets[exerciseId];
  List<LoggedSet> previousFor(String exerciseId) => _previous[exerciseId] ?? const [];

  /// Exercise ids in the order they appear in the workout.
  List<String> get exerciseOrder {
    final seen = <String>[];
    final sorted = [...session.sets]..sort((a, b) => a.order.compareTo(b.order));
    for (final s in sorted) {
      if (!seen.contains(s.exerciseId)) seen.add(s.exerciseId);
    }
    return seen;
  }

  List<LoggedSet> setsFor(String exerciseId) =>
      session.sets.where((s) => s.exerciseId == exerciseId).toList()..sort((a, b) => a.order.compareTo(b.order));

  int get completedCount => session.sets.where((s) => s.completed).length;
  double get volumeKg => session.totalVolumeKg;

  /// Resumes a saved draft or starts a new workout (from a plan day, or empty).
  Future<void> start({Plan? plan, PlanDay? day, WorkoutSession? resume}) async {
    if (resume != null) {
      _session = resume;
      for (final id in exerciseOrder) {
        _previous[id] = await repository.lastSetsFor(id);
      }
      _restoreTargets(day);
    } else {
      final now = DateTime.now().toUtc();
      _session = WorkoutSession(
        id: _uuid.v4(),
        title: day == null ? 'Quick workout' : day.name,
        planId: plan?.id,
        planDayId: day?.id,
        startedAt: now,
        updatedAt: now,
      );
      for (final ex in day?.exercises ?? const <PlanExercise>[]) {
        await _addBlock(ex.exerciseId, ex.exerciseName, ex.muscle, target: ex);
      }
    }
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => notify());
    await _persistNow();
    notify();
  }

  void _restoreTargets(PlanDay? day) {
    for (final ex in day?.exercises ?? const <PlanExercise>[]) {
      _targets[ex.exerciseId] = ex;
    }
  }

  Future<void> addExercise(Exercise e) async {
    if (exerciseOrder.contains(e.id)) return;
    await _addBlock(e.id, e.name, e.muscle);
    _changed();
  }

  /// Adds the planned number of sets, pre-filled from last time if there is a history.
  Future<void> _addBlock(String id, String name, Muscle muscle, {PlanExercise? target}) async {
    if (target != null) _targets[id] = target;
    final previous = await repository.lastSetsFor(id);
    _previous[id] = previous;
    final count = target?.sets ?? (previous.isNotEmpty ? previous.length : 3);
    final nextOrder = session.sets.isEmpty ? 0 : session.sets.map((s) => s.order).reduce((a, b) => a > b ? a : b) + 1;
    final newSets = List.generate(count, (i) {
      final prev = i < previous.length ? previous[i] : (previous.isNotEmpty ? previous.last : null);
      return LoggedSet(
        id: _uuid.v4(),
        exerciseId: id,
        exerciseName: name,
        muscle: muscle,
        order: nextOrder + i,
        reps: prev?.reps ?? target?.repsMax ?? 10,
        weightKg: prev?.weightKg ?? 0,
        completed: false,
      );
    });
    _session = session.copyWith(sets: [...session.sets, ...newSets]);
  }

  void addSet(String exerciseId) {
    final sets = setsFor(exerciseId);
    final last = sets.isNotEmpty ? sets.last : null;
    if (last == null) return;
    final newSet = LoggedSet(
      id: _uuid.v4(),
      exerciseId: exerciseId,
      exerciseName: last.exerciseName,
      muscle: last.muscle,
      order: last.order,
      reps: last.reps,
      weightKg: last.weightKg,
      completed: false,
    );
    // Insert straight after the last set of this exercise and shift later sets down.
    final updated = session.sets.map((s) => s.order > last.order ? s.copyWith(order: s.order + 1) : s).toList()
      ..add(newSet.copyWith(order: last.order + 1));
    _session = session.copyWith(sets: updated);
    _changed();
  }

  void removeSet(String setId) {
    _session = session.copyWith(sets: session.sets.where((s) => s.id != setId).toList());
    _changed();
  }

  void removeExercise(String exerciseId) {
    _session = session.copyWith(sets: session.sets.where((s) => s.exerciseId != exerciseId).toList());
    _changed();
  }

  void updateSet(String setId, {double? weightKg, int? reps}) {
    _session = session.copyWith(
        sets: session.sets.map((s) => s.id == setId ? s.copyWith(weightKg: weightKg, reps: reps) : s).toList());
    _changed(notifyNow: false);
  }

  /// Toggles a set and returns the rest time to start (null when un-ticking a set).
  int? toggleComplete(String setId) {
    LoggedSet? toggled;
    _session = session.copyWith(
      sets: session.sets.map((s) {
        if (s.id != setId) return s;
        toggled = s.copyWith(completed: !s.completed);
        return toggled!;
      }).toList(),
    );
    _changed();
    if (toggled == null || !toggled!.completed) return null;
    return _targets[toggled!.exerciseId]?.restSeconds ?? 90;
  }

  void rename(String title) {
    if (title.trim().isEmpty) return;
    _session = session.copyWith(title: title.trim());
    _changed();
  }

  void _changed({bool notifyNow = true}) {
    if (notifyNow) notify();
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 400), _persistNow);
  }

  Future<void> _persistNow() => repository.saveActive(_session);

  /// Stores the finished workout. Sets that were never ticked are dropped.
  Future<WorkoutSession?> finish({int? effort, String notes = ''}) async {
    final done = session.sets.where((s) => s.completed).toList();
    if (done.isEmpty) {
      error = 'Tick at least one set before finishing.';
      return null;
    }
    final finished = session.copyWith(
      endedAt: DateTime.now().toUtc(),
      effort: effort,
      notes: notes.trim(),
      sets: [for (var i = 0; i < done.length; i++) done[i].copyWith(order: i)],
    );
    final saved = await guard(() async {
      final s = await repository.save(finished);
      await repository.saveActive(null);
      return s;
    });
    if (saved != null) _stopTimers();
    return saved;
  }

  Future<void> discard() async {
    _stopTimers();
    await repository.saveActive(null);
  }

  void _stopTimers() {
    _ticker?.cancel();
    _saveDebounce?.cancel();
  }

  @override
  void dispose() {
    // Make sure the latest edits are on disk before the screen goes away.
    if (_saveDebounce?.isActive ?? false) _persistNow();
    _stopTimers();
    super.dispose();
  }
}
