import 'dart:convert';

import '../../../core/models/enums.dart';

/// One exercise slot inside a plan day, with its targets.
class PlanExercise {
  const PlanExercise({
    required this.exerciseId,
    required this.exerciseName,
    required this.muscle,
    this.sets = 3,
    this.repsMin = 8,
    this.repsMax = 12,
    this.restSeconds = 90,
    this.notes = '',
  });

  final String exerciseId;
  final String exerciseName;
  final Muscle muscle;
  final int sets;
  final int repsMin;
  final int repsMax;
  final int restSeconds;
  final String notes;

  String get repsLabel => repsMin == repsMax ? '$repsMin' : '$repsMin–$repsMax';

  PlanExercise copyWith({int? sets, int? repsMin, int? repsMax, int? restSeconds, String? notes}) => PlanExercise(
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        muscle: muscle,
        sets: sets ?? this.sets,
        repsMin: repsMin ?? this.repsMin,
        repsMax: repsMax ?? this.repsMax,
        restSeconds: restSeconds ?? this.restSeconds,
        notes: notes ?? this.notes,
      );

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'exerciseName': exerciseName,
        'muscle': muscle.name,
        'sets': sets,
        'repsMin': repsMin,
        'repsMax': repsMax,
        'restSeconds': restSeconds,
        'notes': notes,
      };

  factory PlanExercise.fromJson(Map<String, dynamic> j) => PlanExercise(
        exerciseId: j['exerciseId'] as String,
        exerciseName: j['exerciseName'] as String,
        muscle: Muscle.parse(j['muscle'] as String?),
        sets: (j['sets'] as num).toInt(),
        repsMin: (j['repsMin'] as num).toInt(),
        repsMax: (j['repsMax'] as num).toInt(),
        restSeconds: (j['restSeconds'] as num?)?.toInt() ?? 90,
        notes: (j['notes'] as String?) ?? '',
      );
}

/// A training day such as "Push" or "Upper A".
class PlanDay {
  const PlanDay({required this.id, required this.name, this.focus = '', this.exercises = const []});

  final String id;
  final String name;
  final String focus;
  final List<PlanExercise> exercises;

  int get totalSets => exercises.fold(0, (sum, e) => sum + e.sets);

  PlanDay copyWith({String? name, String? focus, List<PlanExercise>? exercises}) =>
      PlanDay(id: id, name: name ?? this.name, focus: focus ?? this.focus, exercises: exercises ?? this.exercises);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'focus': focus,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };

  factory PlanDay.fromJson(Map<String, dynamic> j) => PlanDay(
        id: j['id'] as String,
        name: j['name'] as String,
        focus: (j['focus'] as String?) ?? '',
        exercises: ((j['exercises'] as List?) ?? const [])
            .map((e) => PlanExercise.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

/// A weekly workout plan. Created by hand or by the AI coach (`source == 'ai'`).
class Plan {
  const Plan({
    required this.id,
    required this.name,
    this.goal = Goal.generalFitness,
    this.notes = '',
    this.source = 'manual',
    this.isActive = false,
    this.days = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final Goal goal;
  final String notes;
  final String source;
  final bool isActive;
  final List<PlanDay> days;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isAi => source == 'ai';
  int get exerciseCount => days.fold(0, (sum, d) => sum + d.exercises.length);

  Plan copyWith({String? name, Goal? goal, String? notes, bool? isActive, List<PlanDay>? days, DateTime? updatedAt}) =>
      Plan(
        id: id,
        name: name ?? this.name,
        goal: goal ?? this.goal,
        notes: notes ?? this.notes,
        source: source,
        isActive: isActive ?? this.isActive,
        days: days ?? this.days,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'goal': goal.api,
        'notes': notes,
        'source': source,
        'isActive': isActive,
        'days': days.map((d) => d.toJson()).toList(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
        id: j['id'] as String,
        name: j['name'] as String,
        goal: Goal.parse(j['goal'] as String?),
        notes: (j['notes'] as String?) ?? '',
        source: (j['source'] as String?) ?? 'manual',
        isActive: (j['isActive'] as bool?) ?? false,
        days: ((j['days'] as List?) ?? const []).map((d) => PlanDay.fromJson(Map<String, dynamic>.from(d as Map))).toList(),
        createdAt: DateTime.parse((j['createdAt'] ?? j['updatedAt']) as String),
        updatedAt: DateTime.parse(j['updatedAt'] as String),
      );

  /// Local row. Days are stored as JSON because a plan is always read and written as one unit,
  /// which also mirrors the MongoDB document exactly.
  Map<String, Object?> toRow() => {
        'id': id,
        'name': name,
        'goal': goal.api,
        'notes': notes,
        'source': source,
        'is_active': isActive ? 1 : 0,
        'days_json': jsonEncode(days.map((d) => d.toJson()).toList()),
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory Plan.fromRow(Map<String, Object?> r) => Plan(
        id: r['id'] as String,
        name: r['name'] as String,
        goal: Goal.parse(r['goal'] as String?),
        notes: (r['notes'] as String?) ?? '',
        source: (r['source'] as String?) ?? 'manual',
        isActive: r['is_active'] == 1,
        days: (jsonDecode(r['days_json'] as String) as List)
            .map((d) => PlanDay.fromJson(Map<String, dynamic>.from(d as Map)))
            .toList(),
        createdAt: DateTime.parse(r['created_at'] as String),
        updatedAt: DateTime.parse(r['updated_at'] as String),
      );
}
