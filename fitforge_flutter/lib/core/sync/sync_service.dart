import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/exercises/data/exercise.dart';
import '../../features/history/data/workout_session.dart';
import '../../features/plans/data/plan.dart';
import '../data/app_database.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../network/connectivity_service.dart';
import 'outbox.dart';

enum SyncState { idle, syncing, offline, error }

/// Result of one sync run, shown in Settings and used by the tests.
class SyncReport {
  int pushed = 0;
  int pulled = 0;
  int conflicts = 0;
  int rejected = 0;
  bool completed = false;
  String? error;

  @override
  String toString() => 'pushed=$pushed pulled=$pulled conflicts=$conflicts rejected=$rejected completed=$completed';
}

/// Keeps the local SQLite database and the server in step.
///
/// 1. PUSH: send queued outbox entries to the API in the order they were made
///    (PUT for create/update, DELETE for delete).
/// 2. PULL: `GET /sync?since=cursor` and write every server change into SQLite.
///
/// Conflicts use last-write-wins on `updatedAt`: if the server already holds a newer version
/// it answers 409 with that version, and we keep the server's copy.
/// Sync runs when the app starts, when the connection returns, a moment after every local
/// change, every few minutes while open, and when the user pulls to refresh.
class SyncService extends ChangeNotifier {
  SyncService({
    required this.db,
    required this.outbox,
    required this.api,
    required this.connectivity,
    this.debounce = const Duration(milliseconds: 800),
    this.period = const Duration(minutes: 3),
  });

  final AppDatabase db;
  final Outbox outbox;
  final ApiClient api;
  final ConnectivityService connectivity;
  final Duration debounce;
  final Duration period;

  static const cursorKey = 'sync_cursor';
  static const lastSyncKey = 'last_synced_at';

  SyncState _state = SyncState.idle;
  DateTime? _lastSyncedAt;
  int _pendingCount = 0;
  String? _lastError;
  SyncReport? _lastReport;
  bool _running = false;
  bool _runAgain = false;
  bool _wasOnline = true;
  Timer? _debounceTimer;
  Timer? _periodicTimer;
  Completer<SyncReport>? _current;

  SyncState get state => _state;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  int get pendingCount => _pendingCount;
  String? get lastError => _lastError;
  SyncReport? get lastReport => _lastReport;
  bool get isOnline => connectivity.isOnline;

  bool _started = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    final last = await db.getMeta(lastSyncKey);
    _lastSyncedAt = last == null ? null : DateTime.tryParse(last);
    await refreshPendingCount();
    _wasOnline = connectivity.isOnline;
    connectivity.addListener(_onConnectivityChanged);
    _periodicTimer = Timer.periodic(period, (_) => syncNow());
    unawaited(syncNow());
  }

  void stop() {
    _started = false;
    connectivity.removeListener(_onConnectivityChanged);
    _periodicTimer?.cancel();
    _debounceTimer?.cancel();
  }

  void _onConnectivityChanged() {
    final online = connectivity.isOnline;
    if (online && !_wasOnline) unawaited(syncNow()); // connection came back: flush the outbox
    if (!online) _setState(SyncState.offline);
    _wasOnline = online;
    notifyListeners();
  }

  /// Called by repositories after every local write.
  void requestSync() {
    unawaited(refreshPendingCount());
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () => unawaited(syncNow()));
  }

  Future<void> refreshPendingCount() async {
    _pendingCount = await outbox.count();
    notifyListeners();
  }

  /// Runs one push + pull. If a sync is already running, another run is scheduled straight after
  /// it (so a change made during a sync is never left waiting) and the same future is returned.
  Future<SyncReport> syncNow() {
    if (_running) {
      _runAgain = true;
      return _current!.future;
    }
    _running = true;
    _current = Completer<SyncReport>();
    _run().then((report) {
      _running = false;
      final c = _current!;
      if (_runAgain) {
        _runAgain = false;
        syncNow().then(c.complete);
      } else {
        c.complete(report);
      }
    });
    return _current!.future;
  }

  Future<SyncReport> _run() async {
    final report = SyncReport();
    if (api.token == null) return report;
    if (!connectivity.isOnline) {
      await refreshPendingCount();
      _setState(SyncState.offline);
      return report;
    }
    _setState(SyncState.syncing);
    try {
      final pushedAll = await _push(report);
      if (pushedAll) {
        await _pull(report);
        report.completed = true;
        _lastSyncedAt = DateTime.now();
        await db.setMeta(lastSyncKey, _lastSyncedAt!.toUtc().toIso8601String());
      }
      _lastError = report.error;
      _setState(report.completed ? SyncState.idle : (report.error == null ? SyncState.offline : SyncState.error));
    } on ApiException catch (e) {
      report.error = e.message;
      _lastError = e.message;
      _setState(e.isNetwork ? SyncState.offline : SyncState.error);
    } catch (e) {
      report.error = e.toString();
      _lastError = 'Sync failed: $e';
      _setState(SyncState.error);
    }
    _lastReport = report;
    await refreshPendingCount();
    return report;
  }

  /// Returns true if the whole outbox was sent. Stops at the first network or server failure so
  /// the remaining changes keep their order and are retried next time.
  Future<bool> _push(SyncReport report) async {
    for (final entry in await outbox.pending()) {
      try {
        if (entry.op == OutboxOp.put) {
          final res = await api.put('${entry.entity.path}/${entry.entityId}', entry.payload);
          await outbox.complete(entry);
          final item = res['item'];
          if (item is Map) await _applyIfNotPending(entry.entity, Map<String, dynamic>.from(item));
        } else {
          await api.delete('${entry.entity.path}/${entry.entityId}',
              query: {'updatedAt': entry.payload['updatedAt'] as String?});
          await outbox.complete(entry);
        }
        report.pushed++;
      } on ApiException catch (e) {
        if (e.isNetwork || e.kind == ApiErrorKind.server || e.statusCode == 429 || e.isUnauthorized) {
          await outbox.markFailed(entry, e.message);
          report.error = e.isNetwork ? null : e.message;
          return false;
        }
        if (e.isConflict) {
          // The server has a newer version: last write wins, so the server copy replaces ours.
          await outbox.complete(entry);
          final current = e.conflictCurrent;
          if (current != null) await _applyIfNotPending(entry.entity, current);
          report.conflicts++;
        } else if (entry.op == OutboxOp.delete && e.isNotFound) {
          await outbox.complete(entry); // never reached the server, or already gone: nothing to do
        } else {
          // 400/403/404 on a write can never succeed by retrying; drop it so it cannot block the queue.
          await outbox.complete(entry);
          report.rejected++;
          report.error = 'A change to ${entry.entity.name} was refused: ${e.message}';
        }
      }
    }
    return true;
  }

  Future<void> _pull(SyncReport report) async {
    final cursor = await db.getMeta(cursorKey);
    final res = await api.get('/api/v1/sync', query: {'since': cursor});
    final changed = <String>{};
    final pending = {for (final e in SyncEntity.values) e: await outbox.pendingIds(e)};

    await db.db.transaction((txn) async {
      for (final entity in SyncEntity.values) {
        final items = (res[entity.name] as List?) ?? const [];
        for (final raw in items) {
          final json = Map<String, dynamic>.from(raw as Map);
          // A record with an unsent local edit keeps the local version; it will be pushed next run.
          if (pending[entity]!.contains(json['id'])) continue;
          await _applyRemote(entity, json, txn);
          changed.add(entity.table);
          report.pulled++;
        }
      }
      await db.setMeta(cursorKey, res['serverTime'] as String?, txn: txn);
    });
    if (changed.isNotEmpty) db.notify(changed);
  }

  Future<void> _applyIfNotPending(SyncEntity entity, Map<String, dynamic> json) async {
    if ((await outbox.pendingIds(entity)).contains(json['id'])) return;
    await _applyRemote(entity, json, db.db);
    db.notify({entity.table});
  }

  /// Writes one server record into SQLite, or deletes it if the server sent a tombstone.
  static Future<void> _applyRemote(SyncEntity entity, Map<String, dynamic> json, DatabaseExecutor ex) async {
    final id = json['id'] as String;
    if (json['deletedAt'] != null) {
      await ex.delete(entity.table, where: 'id = ?', whereArgs: [id]);
      return;
    }
    final row = switch (entity) {
      SyncEntity.exercises => Exercise.fromJson(json).toRow(),
      SyncEntity.plans => Plan.fromJson(json).toRow(),
      SyncEntity.sessions => WorkoutSession.fromJson(json).toRow(),
    };
    await ex.insert(entity.table, row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Forgets the cursor so the next sync downloads everything again (used after logout/login).
  Future<void> reset() async {
    await db.setMeta(cursorKey, null);
    await db.setMeta(lastSyncKey, null);
    _lastSyncedAt = null;
    _lastError = null;
    _lastReport = null;
    await refreshPendingCount();
    _setState(SyncState.idle);
  }

  void _setState(SyncState s) {
    _state = s;
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
