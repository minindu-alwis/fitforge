import 'package:flutter/material.dart' show DateTimeRange;

import '../../../core/data/app_database.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/viewmodel/base_view_model.dart';
import '../data/session_repository.dart';
import '../data/workout_session.dart';

enum HistoryFilter { all, thisWeek, thisMonth, custom }

class HistoryViewModel extends BaseViewModel {
  HistoryViewModel({required this.repository, required AppDatabase db}) {
    reloadOn(db, {AppDatabase.tSessions}, load);
  }

  final SessionRepository repository;
  List<WorkoutSession> sessions = const [];
  HistoryFilter filter = HistoryFilter.all;
  DateTimeRange? customRange;
  String query = '';

  (DateTime?, DateTime?) get _range {
    final now = DateTime.now();
    return switch (filter) {
      HistoryFilter.all => (null, null),
      HistoryFilter.thisWeek => (Fmt.startOfWeek(now), null),
      HistoryFilter.thisMonth => (DateTime(now.year, now.month), null),
      HistoryFilter.custom => (customRange?.start, customRange == null ? null : Fmt.dateOnly(customRange!.end).add(const Duration(days: 1))),
    };
  }

  Future<void> load() => guard(() async {
        final (from, to) = _range;
        sessions = await repository.getAll(from: from, to: to, query: query);
      }, showLoading: sessions.isEmpty);

  Future<void> setFilter(HistoryFilter f, {DateTimeRange? range}) {
    filter = f;
    customRange = f == HistoryFilter.custom ? range : null;
    return load();
  }

  Future<void> search(String q) {
    query = q;
    return load();
  }

  /// Sessions grouped by local calendar day, newest day first.
  List<(DateTime, List<WorkoutSession>)> get grouped {
    final map = <DateTime, List<WorkoutSession>>{};
    for (final s in sessions) {
      map.putIfAbsent(Fmt.dateOnly(s.startedAt.toLocal()), () => []).add(s);
    }
    return map.entries.map((e) => (e.key, e.value)).toList();
  }

  double get totalVolume => sessions.fold(0, (s, w) => s + w.totalVolumeKg);

  Future<WorkoutSession?> delete(WorkoutSession s) async {
    await guard(() => repository.delete(s.id), showLoading: false);
    return error == null ? s : null;
  }

  Future<void> undoDelete(WorkoutSession s) => guard(() => repository.save(s), showLoading: false);
}
