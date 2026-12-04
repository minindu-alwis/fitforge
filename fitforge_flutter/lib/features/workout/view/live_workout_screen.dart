import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/navigation.dart';
import '../../../core/models/enums.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rest_timer_ring.dart';
import '../../../core/widgets/set_logger_row.dart';
import '../../auth/view_model/auth_view_model.dart';
import '../view_model/live_workout_view_model.dart';

class LiveWorkoutScreen extends StatelessWidget {
  const LiveWorkoutScreen({super.key});

  Future<void> _rest(BuildContext context, int seconds) async {
    if (seconds <= 0) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            RestTimerRing(
              duration: Duration(seconds: seconds),
              onFinished: () {
                if (Navigator.of(sheetContext).canPop()) Navigator.of(sheetContext).pop();
              },
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _finish(BuildContext context) async {
    final vm = context.read<LiveWorkoutViewModel>();
    final result = await showDialog<(int?, String)>(context: context, builder: (_) => const _FinishDialog());
    if (result == null || !context.mounted) return;
    final saved = await vm.finish(effort: result.$1, notes: result.$2);
    if (!context.mounted) return;
    if (saved != null) {
      final online = context.read<ConnectivityService>().isOnline;
      showSnack(context, online ? 'Workout saved' : 'Workout saved on your phone. It will sync when you are back online.');
      Navigator.pop(context, saved);
    } else if (vm.error != null) {
      showSnack(context, vm.error!);
    }
  }

  Future<void> _leave(BuildContext context) async {
    final vm = context.read<LiveWorkoutViewModel>();
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave workout?'),
        content: const Text('You can keep it and resume later from the dashboard, or discard it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, 'discard'), child: const Text('Discard')),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, 'keep'), child: const Text('Keep for later')),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'discard') await vm.discard();
    if (context.mounted) Navigator.pop(context);
  }

  Future<void> _rename(BuildContext context, LiveWorkoutViewModel vm) async {
    final c = TextEditingController(text: vm.session.title);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Workout name'),
        content: TextField(controller: c, autofocus: true, maxLength: 60),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, c.text), child: const Text('Save')),
        ],
      ),
    );
    c.dispose();
    if (name != null) vm.rename(name);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LiveWorkoutViewModel>();
    final unit = context.select<AuthViewModel, WeightUnit>((a) => a.user?.profile.units ?? WeightUnit.kg);
    final scheme = Theme.of(context).colorScheme;
    if (!vm.started) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave(context);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: () => _leave(context)),
          title: InkWell(
            onTap: () => _rename(context, vm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(vm.session.title, overflow: TextOverflow.ellipsis),
              Text(Fmt.clock(vm.elapsed),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.primary, fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                key: const Key('finish-workout'),
                onPressed: vm.loading ? null : () => _finish(context),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                child: const Text('Finish'),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 120),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  _Metric(label: 'Sets done', value: '${vm.completedCount}/${vm.session.sets.length}'),
                  _Metric(label: 'Volume', value: Fmt.volume(vm.volumeKg, unit)),
                  _Metric(label: 'Exercises', value: '${vm.exerciseOrder.length}'),
                ]),
              ),
            ),
            if (vm.exerciseOrder.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: EmptyState(icon: Icons.add_task, title: 'Empty workout', message: 'Add your first exercise to start logging sets.'),
              ),
            for (final id in vm.exerciseOrder) _ExerciseBlock(exerciseId: id, unit: unit, onRest: (s) => _rest(context, s)),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          key: const Key('add-exercise-live'),
          onPressed: () async {
            final picked = await AppNav.pickExercises(context);
            for (final e in picked ?? const []) {
              await vm.addExercise(e);
            }
          },
          icon: const Icon(Icons.add),
          label: const Text('Add exercise'),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ]);
}

class _ExerciseBlock extends StatelessWidget {
  const _ExerciseBlock({required this.exerciseId, required this.unit, required this.onRest});

  final String exerciseId;
  final WeightUnit unit;
  final ValueChanged<int> onRest;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LiveWorkoutViewModel>();
    final sets = vm.setsFor(exerciseId);
    if (sets.isEmpty) return const SizedBox.shrink();
    final target = vm.targetFor(exerciseId);
    final previous = vm.previousFor(exerciseId);
    final first = sets.first;

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ListTile(
            contentPadding: const EdgeInsets.only(left: 8),
            title: Text(first.exerciseName, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(target == null
                ? (previous.isEmpty ? 'No history yet' : 'Last time: ${previous.length} sets')
                : 'Target ${target.sets} × ${target.repsLabel} · rest ${target.restSeconds}s'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              MuscleChip(first.muscle, dense: true),
              PopupMenuButton<String>(
                tooltip: 'Exercise options',
                onSelected: (_) async {
                  if (await confirmDialog(context, title: 'Remove ${first.exerciseName}?', message: 'All its sets in this workout will be removed.')) {
                    vm.removeExercise(exerciseId);
                  }
                },
                itemBuilder: (_) => const [PopupMenuItem(value: 'remove', child: Text('Remove exercise'))],
              ),
            ]),
          ),
          for (final (i, set) in sets.indexed)
            Dismissible(
              key: ValueKey(set.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                color: Theme.of(context).colorScheme.errorContainer,
                child: const Icon(Icons.delete_outline),
              ),
              onDismissed: (_) => vm.removeSet(set.id),
              child: SetLoggerRow(
                setNumber: i + 1,
                weightKg: set.weightKg,
                reps: set.reps,
                completed: set.completed,
                unit: unit,
                targetReps: target?.repsLabel,
                previous: i < previous.length ? 'last ${Fmt.weight(previous[i].weightKg, unit)}×${previous[i].reps}' : null,
                onChanged: (w, r) => vm.updateSet(set.id, weightKg: w, reps: r),
                onToggleComplete: () {
                  final rest = vm.toggleComplete(set.id);
                  if (rest != null) onRest(rest);
                },
              ),
            ),
          TextButton.icon(onPressed: () => vm.addSet(exerciseId), icon: const Icon(Icons.add), label: const Text('Add set')),
        ]),
      ),
    );
  }
}

class _FinishDialog extends StatefulWidget {
  const _FinishDialog();

  @override
  State<_FinishDialog> createState() => _FinishDialogState();
}

class _FinishDialogState extends State<_FinishDialog> {
  double _effort = 7;
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  static const _labels = {1: 'Very easy', 3: 'Easy', 5: 'Moderate', 7: 'Hard', 9: 'Very hard', 10: 'Max effort'};

  String get _label => _labels.entries.lastWhere((e) => e.key <= _effort.round()).value;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Finish workout'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('How hard was it? ${_effort.round()}/10 · $_label'),
          Slider(value: _effort, min: 1, max: 10, divisions: 9, label: '${_effort.round()}', onChanged: (v) => setState(() => _effort = v)),
          TextField(controller: _notes, maxLength: 500, maxLines: 3, minLines: 1, decoration: const InputDecoration(labelText: 'Notes (optional)')),
          const Text('Sets you did not tick will not be saved.'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep going')),
          FilledButton(
            key: const Key('confirm-finish'),
            onPressed: () => Navigator.pop(context, (_effort.round(), _notes.text)),
            child: const Text('Save workout'),
          ),
        ],
      );
}
