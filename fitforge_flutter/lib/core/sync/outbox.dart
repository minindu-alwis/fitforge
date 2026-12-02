import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../data/app_database.dart';

/// The collections that sync. The value is the REST path on the API.
enum SyncEntity {
  exercises('/api/v1/exercises', AppDatabase.tExercises),
  plans('/api/v1/plans', AppDatabase.tPlans),
  sessions('/api/v1/sessions', AppDatabase.tSessions);

  const SyncEntity(this.path, this.table);
  final String path;
  final String table;

  static SyncEntity parse(String v) => SyncEntity.values.firstWhere((e) => e.name == v);
}

enum OutboxOp { put, delete }

class OutboxEntry {
  const OutboxEntry({
    required this.seq,
    required this.entity,
    required this.entityId,
    required this.op,
    required this.payload,
    required this.attempts,
    this.lastError,
  });

  final int seq;
  final SyncEntity entity;
  final String entityId;
  final OutboxOp op;
  final Map<String, dynamic> payload;
  final int attempts;
  final String? lastError;

  factory OutboxEntry.fromRow(Map<String, Object?> r) => OutboxEntry(
        seq: r['seq'] as int,
        entity: SyncEntity.parse(r['entity'] as String),
        entityId: r['entity_id'] as String,
        op: OutboxOp.values.byName(r['op'] as String),
        payload: Map<String, dynamic>.from(jsonDecode(r['payload'] as String) as Map),
        attempts: r['attempts'] as int,
        lastError: r['last_error'] as String?,
      );
}

/// Queue of local changes waiting to be sent to the server.
///
/// Only the latest change for a record matters (the server replaces the whole record), so
/// [enqueue] removes any older queued change for the same record first. Ten offline edits to one
/// plan therefore become a single PUT when the connection comes back.
class Outbox {
  Outbox(this._db);

  final AppDatabase _db;

  Future<void> enqueue(
    SyncEntity entity,
    String entityId,
    OutboxOp op,
    Map<String, dynamic> payload, {
    required DatabaseExecutor txn,
  }) async {
    await txn.delete(AppDatabase.tOutbox,
        where: 'entity = ? AND entity_id = ?', whereArgs: [entity.name, entityId]);
    await txn.insert(AppDatabase.tOutbox, {
      'entity': entity.name,
      'entity_id': entityId,
      'op': op.name,
      'payload': jsonEncode(payload),
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<OutboxEntry>> pending() async {
    final rows = await _db.db.query(AppDatabase.tOutbox, orderBy: 'seq ASC');
    return rows.map(OutboxEntry.fromRow).toList();
  }

  Future<int> count() async {
    final r = await _db.db.rawQuery('SELECT COUNT(*) AS c FROM ${AppDatabase.tOutbox}');
    return (r.first['c'] as int?) ?? 0;
  }

  Future<Set<String>> pendingIds(SyncEntity entity) async {
    final rows = await _db.db.query(AppDatabase.tOutbox,
        columns: ['entity_id'], where: 'entity = ?', whereArgs: [entity.name]);
    return rows.map((r) => r['entity_id'] as String).toSet();
  }

  /// Removes an entry, but only if it is still the one we sent (a newer edit may have replaced it
  /// while the request was in flight; that newer edit must stay queued).
  Future<void> complete(OutboxEntry entry) =>
      _db.db.delete(AppDatabase.tOutbox, where: 'seq = ?', whereArgs: [entry.seq]);

  Future<void> markFailed(OutboxEntry entry, String error) => _db.db.rawUpdate(
      'UPDATE ${AppDatabase.tOutbox} SET attempts = attempts + 1, last_error = ? WHERE seq = ?', [error, entry.seq]);
}
