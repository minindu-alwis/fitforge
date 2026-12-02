import 'dart:convert';

import '../../../core/data/app_database.dart';
import '../../../core/data/syncable_store.dart';
import '../../../core/sync/outbox.dart';
import 'workout_session.dart';

class SessionRepository {
  SessionRepository(this._store);

  final SyncableStore _store;
  AppDatabase get _db => _store.db;

  static const _activeKey = 'active_workout';

  /// Finished sessions, newest first, optionally limited to a date range (inclusive) and a title search.
  Future<List<WorkoutSession>> getAll({DateTime? from, DateTime? to, String query = '', int? limit}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (from != null) {
      where.add('started_at >= ?');
      args.add(from.toUtc().toIso8601String());
    }
    if (to != null) {
      where.add('started_at < ?');
      args.add(to.toUtc().toIso8601String());
    }
    if (query.trim().isNotEmpty) {
      where.add('title LIKE ?');
      args.add('%${query.trim()}%');
    }
    final rows = await _db.db.query(
      AppDatabase.tSessions,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args,
      orderBy: 'started_at DESC',
      limit: limit,
    );
    return rows.map(WorkoutSession.fromRow).toList();
  }

  Future<WorkoutSession?> getById(String id) async {
    final rows = await _db.db.query(AppDatabase.tSessions, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : WorkoutSession.fromRow(rows.first);
  }

  /// Sets from the most recent session that included this exercise, used to pre-fill the
  /// weight and reps in a new workout ("last time: 60 kg × 10").
  Future<List<LoggedSet>> lastSetsFor(String exerciseId) async {
    final rows = await _db.db.query(
      AppDatabase.tSessions,
      where: 'sets_json LIKE ?',
      whereArgs: ['%"exerciseId":"$exerciseId"%'],
      orderBy: 'started_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return const [];
    return WorkoutSession.fromRow(rows.first).sets.where((s) => s.exerciseId == exerciseId).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
  }

  Future<WorkoutSession> save(WorkoutSession session) async {
    final saved = session.copyWith(updatedAt: DateTime.now().toUtc());
    await _store.put(SyncEntity.sessions, saved.id, saved.toRow(), saved.toJson());
    return saved;
  }

  Future<void> delete(String id) => _store.delete(SyncEntity.sessions, id);

  // ---------- in-progress workout (local only, survives the app being closed) ----------
  Future<WorkoutSession?> loadActive() async {
    final raw = await _db.getMeta(_activeKey);
    if (raw == null) return null;
    try {
      return WorkoutSession.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } on Object {
      await _db.setMeta(_activeKey, null); // corrupt draft: drop it rather than crash
      return null;
    }
  }

  Future<void> saveActive(WorkoutSession? session) =>
      _db.setMeta(_activeKey, session == null ? null : jsonEncode(session.toJson()));
}
