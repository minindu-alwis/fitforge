import '../../../core/models/enums.dart';
import '../../../core/utils/formatters.dart';
import '../../history/data/workout_session.dart';

/// Best lift for one exercise, by estimated one-rep max.
class PersonalRecord {
  const PersonalRecord({
    required this.exerciseId,
    required this.exerciseName,
    required this.weightKg,
    required this.reps,
    required this.estimatedOneRepMax,
    required this.date,
  });

  final String exerciseId;
  final String exerciseName;
  final double weightKg;
  final int reps;
  final double estimatedOneRepMax;
  final DateTime date;
}

/// Pure functions that turn a list of sessions into the numbers on the dashboard.
/// Kept free of Flutter and the database so they are easy to unit test.
class WorkoutStats {
  WorkoutStats._();

  static List<WorkoutSession> inRange(List<WorkoutSession> sessions, DateTime from, DateTime to) => sessions
      .where((s) => !s.startedAt.toLocal().isBefore(from) && s.startedAt.toLocal().isBefore(to))
      .toList();

  /// Completed sets per muscle group in the given sessions (feeds the muscle heat map).
  static Map<Muscle, int> setsPerMuscle(List<WorkoutSession> sessions) {
    final map = <Muscle, int>{};
    for (final s in sessions) {
      for (final set in s.completedSets) {
        map[set.muscle] = (map[set.muscle] ?? 0) + 1;
      }
    }
    return map;
  }

  /// Total volume (kg) for each of the last [weeks] weeks, oldest first. Index weeks-1 is this week.
  static List<double> weeklyVolume(List<WorkoutSession> sessions, {int weeks = 8, DateTime? now}) {
    final thisWeek = Fmt.startOfWeek(now ?? DateTime.now());
    final result = List<double>.filled(weeks, 0);
    for (final s in sessions) {
      final start = Fmt.startOfWeek(s.startedAt);
      final index = weeks - 1 - (thisWeek.difference(start).inDays / 7).round();
      if (index >= 0 && index < weeks) result[index] += s.totalVolumeKg;
    }
    return result;
  }

  /// Which days of the current week (Mon=0 … Sun=6) have at least one workout.
  static List<bool> daysTrainedThisWeek(List<WorkoutSession> sessions, {DateTime? now}) {
    final start = Fmt.startOfWeek(now ?? DateTime.now());
    final days = List<bool>.filled(7, false);
    for (final s in sessions) {
      final diff = Fmt.dateOnly(s.startedAt.toLocal()).difference(start).inDays;
      if (diff >= 0 && diff < 7) days[diff] = true;
    }
    return days;
  }

  /// Number of consecutive weeks (ending with this week or last week) that met the weekly target.
  static int weekStreak(List<WorkoutSession> sessions, int weeklyTarget, {DateTime? now}) {
    final thisWeek = Fmt.startOfWeek(now ?? DateTime.now());
    final counts = <DateTime, int>{};
    for (final s in sessions) {
      final w = Fmt.startOfWeek(s.startedAt);
      counts[w] = (counts[w] ?? 0) + 1;
    }
    var streak = 0;
    var week = thisWeek;
    // The current week only counts once the target is reached; an unfinished week does not break the streak.
    if ((counts[week] ?? 0) < weeklyTarget) week = week.subtract(const Duration(days: 7));
    while ((counts[week] ?? 0) >= weeklyTarget) {
      streak++;
      week = DateTime(week.year, week.month, week.day - 7);
    }
    return streak;
  }

  /// Best estimated 1RM for each exercise, highest first.
  static List<PersonalRecord> personalRecords(List<WorkoutSession> sessions, {int limit = 5}) {
    final best = <String, PersonalRecord>{};
    for (final s in sessions) {
      for (final set in s.completedSets) {
        final e1rm = set.estimatedOneRepMax;
        if (e1rm <= 0) continue;
        final current = best[set.exerciseId];
        if (current == null || e1rm > current.estimatedOneRepMax) {
          best[set.exerciseId] = PersonalRecord(
            exerciseId: set.exerciseId,
            exerciseName: set.exerciseName,
            weightKg: set.weightKg,
            reps: set.reps,
            estimatedOneRepMax: e1rm,
            date: s.startedAt,
          );
        }
      }
    }
    final list = best.values.toList()..sort((a, b) => b.estimatedOneRepMax.compareTo(a.estimatedOneRepMax));
    return list.take(limit).toList();
  }
}
