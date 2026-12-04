import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// The on-device SQLite database. It is the app's source of truth: every screen reads from here,
/// so the app keeps working with no connection. The server copy is kept in step by SyncService.
class AppDatabase {
  AppDatabase._(this.db);

  final Database db;
  final _changes = StreamController<Set<String>>.broadcast();

  static const int version = 1;
  static const tExercises = 'exercises';
  static const tPlans = 'plans';
  static const tSessions = 'sessions';
  static const tOutbox = 'outbox';
  static const tMeta = 'meta';

  /// Emits the names of the tables that changed, so view-models can reload when a sync pulls
  /// new data in the background.
  Stream<Set<String>> get changes => _changes.stream;

  void notify(Set<String> tables) {
    if (!_changes.isClosed) _changes.add(tables);
  }

  static Future<AppDatabase> open({String? path, DatabaseFactory? factory}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'fitforge.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, v) => _createSchema(db),
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _createSchema(Database db) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE $tExercises (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        muscle TEXT NOT NULL,
        equipment TEXT NOT NULL,
        instructions TEXT NOT NULL DEFAULT '',
        is_custom INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )''');
    batch.execute('CREATE INDEX idx_exercises_muscle ON $tExercises(muscle)');
    batch.execute('''
      CREATE TABLE $tPlans (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        goal TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        source TEXT NOT NULL DEFAULT 'manual',
        is_active INTEGER NOT NULL DEFAULT 0,
        days_json TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE $tSessions (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        plan_id TEXT,
        plan_day_id TEXT,
        started_at TEXT NOT NULL,
        ended_at TEXT,
        notes TEXT NOT NULL DEFAULT '',
        effort INTEGER,
        sets_json TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )''');
    batch.execute('CREATE INDEX idx_sessions_started ON $tSessions(started_at)');
    // Changes made on the phone that the server has not confirmed yet, in the order they were made.
    batch.execute('''
      CREATE TABLE $tOutbox (
        seq INTEGER PRIMARY KEY AUTOINCREMENT,
        entity TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        op TEXT NOT NULL CHECK (op IN ('put', 'delete')),
        payload TEXT NOT NULL,
        created_at TEXT NOT NULL,
        attempts INTEGER NOT NULL DEFAULT 0,
        last_error TEXT
      )''');
    batch.execute('CREATE INDEX idx_outbox_entity ON $tOutbox(entity, entity_id)');
    batch.execute('CREATE TABLE $tMeta (key TEXT PRIMARY KEY, value TEXT)');
    await batch.commit(noResult: true);
  }

  // ---------- meta (key/value) ----------
  Future<String?> getMeta(String key, {DatabaseExecutor? txn}) async {
    final rows = await (txn ?? db).query(tMeta, where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setMeta(String key, String? value, {DatabaseExecutor? txn}) async {
    final ex = txn ?? db;
    if (value == null) {
      await ex.delete(tMeta, where: 'key = ?', whereArgs: [key]);
    } else {
      await ex.insert(tMeta, {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  /// Wipes every table (used on logout so the next user never sees the previous user's data).
  Future<void> clearAll() async {
    await db.transaction((txn) async {
      for (final t in [tExercises, tPlans, tSessions, tOutbox, tMeta]) {
        await txn.delete(t);
      }
    });
    notify({tExercises, tPlans, tSessions, tOutbox});
  }

  Future<void> close() async {
    await _changes.close();
    await db.close();
  }
}
