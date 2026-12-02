import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../core/config/app_config.dart';
import '../core/data/app_database.dart';
import '../core/data/syncable_store.dart';
import '../core/network/api_client.dart';
import '../core/network/connectivity_service.dart';
import '../core/sync/outbox.dart';
import '../core/sync/sync_service.dart';
import '../features/ai_coach/data/ai_coach_repository.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/token_storage.dart';
import '../features/exercises/data/exercise_repository.dart';
import '../features/history/data/session_repository.dart';
import '../features/plans/data/plan_repository.dart';

/// Builds every long-lived object once, in dependency order (composition root).
/// Screens never construct these themselves; they receive them through Provider.
class AppDependencies {
  AppDependencies._({
    required this.config,
    required this.db,
    required this.api,
    required this.connectivity,
    required this.sync,
    required this.auth,
    required this.exercises,
    required this.plans,
    required this.sessions,
    required this.aiCoach,
  });

  final AppConfig config;
  final AppDatabase db;
  final ApiClient api;
  final ConnectivityService connectivity;
  final SyncService sync;
  final AuthRepository auth;
  final ExerciseRepository exercises;
  final PlanRepository plans;
  final SessionRepository sessions;
  final AiCoachRepository aiCoach;

  static Future<AppDependencies> create({
    SharedPreferences? prefs,
    String? databasePath,
    DatabaseFactory? databaseFactory,
    TokenStorage? tokenStorage,
    ApiClient? apiClient,
    bool listenToConnectivity = true,
  }) async {
    final config = AppConfig(prefs ?? await SharedPreferences.getInstance());
    final db = await AppDatabase.open(path: databasePath, factory: databaseFactory);
    final api = apiClient ?? ApiClient(config: config);
    final connectivity = ConnectivityService(config);
    if (listenToConnectivity) await connectivity.init();
    final outbox = Outbox(db);
    final sync = SyncService(db: db, outbox: outbox, api: api, connectivity: connectivity);
    final store = SyncableStore(db: db, outbox: outbox, sync: sync);

    return AppDependencies._(
      config: config,
      db: db,
      api: api,
      connectivity: connectivity,
      sync: sync,
      auth: AuthRepository(api: api, db: db, tokens: tokenStorage ?? SecureTokenStorage()),
      exercises: ExerciseRepository(store),
      plans: PlanRepository(store),
      sessions: SessionRepository(store),
      aiCoach: AiCoachRepository(api),
    );
  }
}
