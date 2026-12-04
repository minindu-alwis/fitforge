import '../../../core/data/app_database.dart';
import '../../../core/viewmodel/base_view_model.dart';
import '../data/session_repository.dart';
import '../data/workout_session.dart';

/// View and edit one past workout (fix a wrong weight, change the title, remove a set...).
class SessionDetailViewModel extends BaseViewModel {
  SessionDetailViewModel({required this.repository, required this.sessionId, required AppDatabase db}) {
    reloadOn(db, {AppDatabase.tSessions}, () async {
      if (!editing) await load();
    });
  }

  final SessionRepository repository;
  final String sessionId;

  WorkoutSession? session;
  WorkoutSession? _draft;
  bool notFound = false;

  bool get editing => _draft != null;
  WorkoutSession? get view => _draft ?? session;

  Future<void> load() => guard(() async {
        session = await repository.getById(sessionId);
        notFound = session == null;
      });

  void startEditing() {
    _draft = session;
    notify();
  }

  void cancelEditing() {
    _draft = null;
    notify();
  }

  void setTitle(String v) => _draft = _draft?.copyWith(title: v);
  void setNotes(String v) => _draft = _draft?.copyWith(notes: v);

  void setEffort(int? v) {
    _draft = _draft?.copyWith(effort: v, clearEffort: v == null);
    notify();
  }

  void updateSet(String setId, {int? reps, double? weightKg}) {
    final d = _draft;
    if (d == null) return;
    _draft = d.copyWith(sets: d.sets.map((s) => s.id == setId ? s.copyWith(reps: reps, weightKg: weightKg) : s).toList());
  }

  void removeSet(String setId) {
    final d = _draft;
    if (d == null) return;
    _draft = d.copyWith(sets: d.sets.where((s) => s.id != setId).toList());
    notify();
  }

  /// Returns an error message, or null if saved.
  Future<String?> save() async {
    final d = _draft;
    if (d == null) return null;
    if (d.title.trim().isEmpty) return 'Title is required';
    if (d.title.trim().length > 60) return 'Keep the title under 60 characters';
    if (d.sets.isEmpty) return 'A workout needs at least one set. Delete the workout instead.';
    if (d.sets.any((s) => s.reps < 0 || s.reps > 200 || s.weightKg < 0 || s.weightKg > 1000)) {
      return 'Check the reps (0–200) and weights (0–1000 kg)';
    }
    final saved = await guard(() => repository.save(d.copyWith(title: d.title.trim(), notes: d.notes.trim())));
    if (saved == null) return error;
    session = saved;
    _draft = null;
    notify();
    return null;
  }

  Future<bool> delete() async {
    await guard(() => repository.delete(sessionId));
    return error == null;
  }
}
