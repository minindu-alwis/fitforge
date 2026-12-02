import 'package:sqflite/sqflite.dart';

import '../sync/outbox.dart';
import '../sync/sync_service.dart';
import 'app_database.dart';

/// The single write path for synced data. Each write updates the local table AND queues the
/// change in the outbox inside one SQLite transaction, so the two can never disagree, even if
/// the app is killed half-way. The UI updates straight away; the server catches up later.
class SyncableStore {
  SyncableStore({required this.db, required this.outbox, required this.sync});

  final AppDatabase db;
  final Outbox outbox;
  final SyncService sync;

  Future<void> put(SyncEntity entity, String id, Map<String, Object?> row, Map<String, dynamic> json) =>
      putMany(entity, [(id: id, row: row, json: json)]);

  Future<void> putMany(SyncEntity entity, List<({String id, Map<String, Object?> row, Map<String, dynamic> json})> items) async {
    if (items.isEmpty) return;
    await db.db.transaction((txn) async {
      for (final item in items) {
        await txn.insert(entity.table, item.row, conflictAlgorithm: ConflictAlgorithm.replace);
        await outbox.enqueue(entity, item.id, OutboxOp.put, item.json, txn: txn);
      }
    });
    db.notify({entity.table});
    sync.requestSync();
  }

  Future<void> delete(SyncEntity entity, String id) async {
    final deletedAt = DateTime.now().toUtc().toIso8601String();
    await db.db.transaction((txn) async {
      await txn.delete(entity.table, where: 'id = ?', whereArgs: [id]);
      await outbox.enqueue(entity, id, OutboxOp.delete, {'updatedAt': deletedAt}, txn: txn);
    });
    db.notify({entity.table});
    sync.requestSync();
  }
}
