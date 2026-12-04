import 'package:fitforge/core/config/app_config.dart';
import 'package:fitforge/core/data/app_database.dart';
import 'package:fitforge/core/data/syncable_store.dart';
import 'package:fitforge/core/network/api_client.dart';
import 'package:fitforge/core/network/connectivity_service.dart';
import 'package:fitforge/core/sync/outbox.dart';
import 'package:fitforge/core/sync/sync_service.dart';
import 'package:fitforge/features/history/data/session_repository.dart';
import 'package:fitforge/features/history/data/workout_session.dart';
import 'package:fitforge/features/plans/data/plan.dart';
import 'package:fitforge/features/plans/data/plan_repository.dart';
import 'package:fitforge/core/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_server.dart';

/// End-to-end tests of the offline-first data flow: SQLite + outbox + SyncService + ApiClient
/// talking to an in-memory copy of the REST API.
void main() {
  sqfliteFfiInit();

  late FakeServer server;
  late AppDatabase db;
  late ConnectivityService connectivity;
  late SyncService sync;
  late Outbox outbox;
  late PlanRepository plans;
  late SessionRepository sessions;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final config = AppConfig(await SharedPreferences.getInstance());
    server = FakeServer();
    db = await AppDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    final api = ApiClient(config: config, httpClient: server.client)..token = 'test-token';
    connectivity = ConnectivityService(config);
    outbox = Outbox(db);
    // A long debounce so the tests decide exactly when a sync runs.
    sync = SyncService(db: db, outbox: outbox, api: api, connectivity: connectivity, debounce: const Duration(hours: 1));
    final store = SyncableStore(db: db, outbox: outbox, sync: sync);
    plans = PlanRepository(store);
    sessions = SessionRepository(store);
  });

  tearDown(() async {
    sync.dispose();
    await db.close();
  });

  Plan newPlan(String id, String name) {
    final now = DateTime.now().toUtc();
    return Plan(
      id: id,
      name: name,
      days: const [
        PlanDay(id: 'd1', name: 'Push', exercises: [
          PlanExercise(exerciseId: 'ex-bench-press', exerciseName: 'Barbell Bench Press', muscle: Muscle.chest),
        ]),
      ],
      createdAt: now,
      updatedAt: now,
    );
  }

  test('changes made offline are kept locally and queued, then uploaded when back online', () async {
    connectivity.setHasNetwork(false);
    await plans.save(newPlan('p1', 'Offline plan'));
    await sessions.save(WorkoutSession(
      id: 's1',
      title: 'Gym with no signal',
      startedAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
      sets: const [
        LoggedSet(id: 'x', exerciseId: 'ex-bench-press', exerciseName: 'Bench', muscle: Muscle.chest, order: 0, reps: 8, weightKg: 70),
      ],
    ));

    // Visible in the app immediately, nothing sent yet.
    expect((await plans.getAll()).single.name, 'Offline plan');
    expect(await outbox.count(), 2);
    final report = await sync.syncNow();
    expect(report.pushed, 0);
    expect(sync.state, SyncState.offline);
    expect(server.log, isEmpty);

    // Connection comes back.
    connectivity.setHasNetwork(true);
    final online = await sync.syncNow();
    expect(online.completed, isTrue);
    expect(online.pushed, 2);
    expect(await outbox.count(), 0);
    expect(server.data['plans']!['p1']!['name'], 'Offline plan');
    expect(server.data['sessions']!['s1']!['sets'], hasLength(1));
    expect(server.log, containsAll(['PUT /api/v1/plans/p1', 'PUT /api/v1/sessions/s1', 'GET /api/v1/sync']));
  });

  test('many offline edits to one record are sent as a single PUT', () async {
    connectivity.setHasNetwork(false);
    var plan = await plans.save(newPlan('p2', 'v1'));
    for (var i = 2; i <= 5; i++) {
      plan = await plans.save(plan.copyWith(name: 'v$i'));
    }
    expect(await outbox.count(), 1);

    connectivity.setHasNetwork(true);
    await sync.syncNow();
    expect(server.log.where((l) => l == 'PUT /api/v1/plans/p2'), hasLength(1));
    expect(server.data['plans']!['p2']!['name'], 'v5');
  });

  test('a conflict keeps the newer server copy (last write wins)', () async {
    final local = await plans.save(newPlan('p3', 'Edited on this phone'));
    // Someone edited the same plan later on another device.
    server.seed('plans', {
      ...local.toJson(),
      'name': 'Edited later on the tablet',
      'updatedAt': local.updatedAt.add(const Duration(minutes: 5)).toIso8601String(),
    });

    final report = await sync.syncNow();
    expect(report.conflicts, 1);
    expect(await outbox.count(), 0);
    expect((await plans.getById('p3'))!.name, 'Edited later on the tablet');
  });

  test('pull downloads new server records and removes records deleted elsewhere', () async {
    final now = DateTime.now().toUtc();
    server.seed('exercises', {
      'id': 'ex-squat', 'name': 'Back Squat', 'muscle': 'quads', 'equipment': 'barbell', 'instructions': '',
      'isCustom': false, 'updatedAt': now.toIso8601String(), 'deletedAt': null,
    });
    server.seed('plans', {...newPlan('p4', 'From the web').toJson(), 'deletedAt': null});
    await sync.syncNow();
    expect((await plans.getById('p4'))?.name, 'From the web');
    final exerciseRows = await db.db.query(AppDatabase.tExercises);
    expect(exerciseRows.single['name'], 'Back Squat');

    // Deleted on another device: the next pull receives a tombstone.
    server.data['plans']!['p4']!.addAll({'deletedAt': now.toIso8601String(), 'syncedAt': '2027-01-01T00:00:00.000Z'});
    final second = await sync.syncNow();
    expect(second.pulled, 1);
    expect(await plans.getById('p4'), isNull);
  });

  test('a local delete is sent as DELETE and survives a failed attempt', () async {
    await plans.save(newPlan('p5', 'To delete'));
    await sync.syncNow();
    expect(server.data['plans']!.containsKey('p5'), isTrue);

    await plans.delete('p5');
    server.down = true; // server unreachable on the first try
    final failed = await sync.syncNow();
    expect(failed.completed, isFalse);
    expect(await outbox.count(), 1, reason: 'the delete must stay queued');

    server.down = false;
    await sync.syncNow();
    expect(await outbox.count(), 0);
    expect(server.data['plans']!['p5']!['deletedAt'], isNotNull);
  });

  test('a record with an unsent local edit is not overwritten by an older pull', () async {
    final local = await plans.save(newPlan('p6', 'Mine (unsent)'));
    connectivity.setHasNetwork(false);
    // Server has an older copy that would arrive in a pull.
    server.seed('plans', {...local.toJson(), 'name': 'Old server copy', 'updatedAt': '2020-01-01T00:00:00.000Z', 'deletedAt': null});
    connectivity.setHasNetwork(true);
    await sync.syncNow(); // pushes first, so the server now has the newer local copy
    expect(server.data['plans']!['p6']!['name'], 'Mine (unsent)');
    expect((await plans.getById('p6'))!.name, 'Mine (unsent)');
  });

  test('setting a plan active deactivates the previous active plan', () async {
    await plans.save(newPlan('a', 'A').copyWith(isActive: true));
    await plans.save(newPlan('b', 'B').copyWith(isActive: true));
    expect((await plans.getActive())!.id, 'b');
    expect((await plans.getById('a'))!.isActive, isFalse);
  });

  test('the in-progress workout draft survives a restart and can be cleared', () async {
    final draft = WorkoutSession(id: 'live', title: 'Legs', startedAt: DateTime.now().toUtc(), updatedAt: DateTime.now().toUtc());
    await sessions.saveActive(draft);
    expect((await sessions.loadActive())!.title, 'Legs');
    expect(await outbox.count(), 0, reason: 'drafts are local only');
    await sessions.saveActive(null);
    expect(await sessions.loadActive(), isNull);
  });
}
