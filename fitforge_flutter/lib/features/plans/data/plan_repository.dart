import 'package:uuid/uuid.dart';

import '../../../core/data/app_database.dart';
import '../../../core/data/syncable_store.dart';
import '../../../core/sync/outbox.dart';
import 'plan.dart';

class PlanRepository {
  PlanRepository(this._store);

  final SyncableStore _store;
  AppDatabase get _db => _store.db;

  Future<List<Plan>> getAll({String query = ''}) async {
    final q = query.trim();
    final rows = await _db.db.query(
      AppDatabase.tPlans,
      where: q.isEmpty ? null : 'name LIKE ?',
      whereArgs: q.isEmpty ? null : ['%$q%'],
      orderBy: 'is_active DESC, updated_at DESC',
    );
    return rows.map(Plan.fromRow).toList();
  }

  Future<Plan?> getById(String id) async {
    final rows = await _db.db.query(AppDatabase.tPlans, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Plan.fromRow(rows.first);
  }

  Future<Plan?> getActive() async {
    final rows = await _db.db.query(AppDatabase.tPlans, where: 'is_active = 1', limit: 1);
    return rows.isEmpty ? null : Plan.fromRow(rows.first);
  }

  /// Saves (creates or updates) a plan. If it is marked active, every other plan is deactivated
  /// in the same transaction.
  Future<Plan> save(Plan plan) async {
    final saved = plan.copyWith(updatedAt: DateTime.now().toUtc());
    final items = [(id: saved.id, row: saved.toRow(), json: saved.toJson())];
    if (saved.isActive) {
      for (final other in await getAll()) {
        if (other.id != saved.id && other.isActive) {
          final off = other.copyWith(isActive: false, updatedAt: saved.updatedAt);
          items.add((id: off.id, row: off.toRow(), json: off.toJson()));
        }
      }
    }
    await _store.putMany(SyncEntity.plans, items);
    return saved;
  }

  Future<Plan> setActive(Plan plan, bool active) => save(plan.copyWith(isActive: active));

  Future<Plan> duplicate(Plan plan) {
    final now = DateTime.now().toUtc();
    final uuid = const Uuid();
    final copy = Plan(
      id: uuid.v4(),
      name: plan.name.length > 53 ? '${plan.name.substring(0, 53)} (copy)' : '${plan.name} (copy)',
      goal: plan.goal,
      notes: plan.notes,
      source: plan.source,
      days: plan.days.map((d) => PlanDay(id: uuid.v4(), name: d.name, focus: d.focus, exercises: d.exercises)).toList(),
      createdAt: now,
      updatedAt: now,
    );
    return save(copy);
  }

  Future<void> delete(String id) => _store.delete(SyncEntity.plans, id);
}
