import 'dart:convert';

import '../../../core/models/enums.dart';

/// One logged set: reps × weight for an exercise.
class LoggedSet {
  const LoggedSet({
    required this.id,
    required this.exerciseId,
    required this.exerciseName,
    required this.muscle,
    required this.order,
    required this.reps,
    required this.weightKg,
    this.completed = true,
  });

  final String id;
  final String exerciseId;
  final String exerciseName;
  final Muscle muscle;
  final int order;
  final int reps;
  final double weightKg;
  final bool completed;

  /// Volume = reps × weight. Bodyweight sets count reps only (weight 0).
  double get volumeKg => completed ? reps * weightKg : 0;

  /// Estimated one-rep max using the Epley formula: w × (1 + reps / 30).
  double get estimatedOneRepMax => reps <= 0 || weightKg <= 0 ? 0 : (reps == 1 ? weightKg : weightKg * (1 + reps / 30));

  LoggedSet copyWith({int? order, int? reps, double? weightKg, bool? completed}) => LoggedSet(
        id: id,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        muscle: muscle,
        order: order ?? this.order,
        reps: reps ?? this.reps,
        weightKg: weightKg ?? this.weightKg,
        completed: completed ?? this.completed,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'exerciseId': exerciseId,
        'exerciseName': exerciseName,
        'muscle': muscle.name,
        'order': order,
        'reps': reps,
        'weightKg': weightKg,
        'completed': completed,
      };

  factory LoggedSet.fromJson(Map<String, dynamic> j) => LoggedSet(
        id: j['id'] as String,
        exerciseId: j['exerciseId'] as String,
        exerciseName: j['exerciseName'] as String,
        muscle: Muscle.parse(j['muscle'] as String?),
        order: (j['order'] as num).toInt(),
        reps: (j['reps'] as num).toInt(),
        weightKg: (j['weightKg'] as num).toDouble(),
        completed: (j['completed'] as bool?) ?? true,
      );
}

/// A finished (or in-progress) workout.
class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.title,
    this.planId,
    this.planDayId,
    required this.startedAt,
    this.endedAt,
    this.notes = '',
    this.effort,
    this.sets = const [],
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String? planId;
  final String? planDayId;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String notes;
  final int? effort;
  final List<LoggedSet> sets;
  final DateTime updatedAt;

  Duration get duration => (endedAt ?? DateTime.now()).difference(startedAt);
  List<LoggedSet> get completedSets => sets.where((s) => s.completed).toList();
  double get totalVolumeKg => sets.fold(0, (sum, s) => sum + s.volumeKg);
  int get exerciseCount => sets.map((s) => s.exerciseId).toSet().length;

  /// Sets grouped by exercise, in the order the exercises were first logged.
  Map<String, List<LoggedSet>> get setsByExercise {
    final sorted = [...sets]..sort((a, b) => a.order.compareTo(b.order));
    final map = <String, List<LoggedSet>>{};
    for (final s in sorted) {
      map.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    return map;
  }

  WorkoutSession copyWith({
    String? title,
    DateTime? startedAt,
    DateTime? endedAt,
    String? notes,
    int? effort,
    bool clearEffort = false,
    List<LoggedSet>? sets,
    DateTime? updatedAt,
  }) =>
      WorkoutSession(
        id: id,
        title: title ?? this.title,
        planId: planId,
        planDayId: planDayId,
        startedAt: startedAt ?? this.startedAt,
        endedAt: endedAt ?? this.endedAt,
        notes: notes ?? this.notes,
        effort: clearEffort ? null : (effort ?? this.effort),
        sets: sets ?? this.sets,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'planId': planId,
        'planDayId': planDayId,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'endedAt': endedAt?.toUtc().toIso8601String(),
        'notes': notes,
        'effort': effort,
        'sets': sets.map((s) => s.toJson()).toList(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory WorkoutSession.fromJson(Map<String, dynamic> j) => WorkoutSession(
        id: j['id'] as String,
        title: j['title'] as String,
        planId: j['planId'] as String?,
        planDayId: j['planDayId'] as String?,
        startedAt: DateTime.parse(j['startedAt'] as String),
        endedAt: j['endedAt'] == null ? null : DateTime.parse(j['endedAt'] as String),
        notes: (j['notes'] as String?) ?? '',
        effort: (j['effort'] as num?)?.toInt(),
        sets: ((j['sets'] as List?) ?? const []).map((s) => LoggedSet.fromJson(Map<String, dynamic>.from(s as Map))).toList(),
        updatedAt: DateTime.parse(j['updatedAt'] as String),
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'title': title,
        'plan_id': planId,
        'plan_day_id': planDayId,
        'started_at': startedAt.toUtc().toIso8601String(),
        'ended_at': endedAt?.toUtc().toIso8601String(),
        'notes': notes,
        'effort': effort,
        'sets_json': jsonEncode(sets.map((s) => s.toJson()).toList()),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory WorkoutSession.fromRow(Map<String, Object?> r) => WorkoutSession(
        id: r['id'] as String,
        title: r['title'] as String,
        planId: r['plan_id'] as String?,
        planDayId: r['plan_day_id'] as String?,
        startedAt: DateTime.parse(r['started_at'] as String),
        endedAt: r['ended_at'] == null ? null : DateTime.parse(r['ended_at'] as String),
        notes: (r['notes'] as String?) ?? '',
        effort: (r['effort'] as num?)?.toInt(),
        sets: (jsonDecode(r['sets_json'] as String) as List)
            .map((s) => LoggedSet.fromJson(Map<String, dynamic>.from(s as Map)))
            .toList(),
        updatedAt: DateTime.parse(r['updated_at'] as String),
      );
}
