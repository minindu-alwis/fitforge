import 'package:uuid/uuid.dart';

import '../../../core/data/app_database.dart';
import '../../../core/data/syncable_store.dart';
import '../../../core/models/enums.dart';
import '../../../core/sync/outbox.dart';
import 'exercise.dart';

class ExerciseRepository {
  ExerciseRepository(this._store);

  final SyncableStore _store;
  AppDatabase get _db => _store.db;

  Future<List<Exercise>> getAll({String query = '', Muscle? muscle, bool customOnly = false}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (query.trim().isNotEmpty) {
      where.add('name LIKE ?');
      args.add('%${query.trim()}%');
    }
    if (muscle != null) {
      where.add('muscle = ?');
      args.add(muscle.name);
    }
    if (customOnly) where.add('is_custom = 1');
    final rows = await _db.db.query(
      AppDatabase.tExercises,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args,
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(Exercise.fromRow).toList();
  }

  Future<Exercise?> getById(String id) async {
    final rows = await _db.db.query(AppDatabase.tExercises, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Exercise.fromRow(rows.first);
  }

  Future<bool> nameExists(String name, {String? exceptId}) async {
    final rows = await _db.db.query(AppDatabase.tExercises,
        columns: ['id'], where: 'LOWER(name) = LOWER(?)', whereArgs: [name.trim()]);
    return rows.any((r) => r['id'] != exceptId);
  }

  /// Creates a new custom exercise, or updates an existing custom one.
  Future<Exercise> saveCustom({
    String? id,
    required String name,
    required Muscle muscle,
    required Equipment equipment,
    String instructions = '',
  }) async {
    final exercise = Exercise(
      id: id ?? const Uuid().v4(),
      name: name.trim(),
      muscle: muscle,
      equipment: equipment,
      instructions: instructions.trim(),
      isCustom: true,
      updatedAt: DateTime.now().toUtc(),
    );
    await _store.put(SyncEntity.exercises, exercise.id, exercise.toRow(), exercise.toJson());
    return exercise;
  }

  Future<void> deleteCustom(Exercise exercise) {
    if (!exercise.isCustom) throw StateError('Built-in exercises cannot be deleted');
    return _store.delete(SyncEntity.exercises, exercise.id);
  }
}
