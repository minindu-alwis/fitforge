import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/models/enums.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../auth/view_model/auth_view_model.dart';
import '../data/workout_session.dart';
import '../view_model/session_detail_view_model.dart';

/// Details of one workout. The pencil switches to edit mode, where the title, notes, effort and
/// every set's reps and weight can be corrected, and sets can be removed.
class SessionDetailScreen extends StatelessWidget {
  const SessionDetailScreen({super.key});

  Future<void> _delete(BuildContext context, SessionDetailViewModel vm) async {
    final ok = await confirmDialog(context, title: 'Delete workout?', message: 'This cannot be undone from this screen.');
    if (!ok) return;
    if (await vm.delete() && context.mounted) {
      showSnack(context, 'Workout deleted');
      Navigator.pop(context);
    }
  }

  Future<void> _save(BuildContext context, SessionDetailViewModel vm) async {
    FocusScope.of(context).unfocus();
    final error = await vm.save();
    if (!context.mounted) return;
    showSnack(context, error ?? 'Changes saved');
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SessionDetailViewModel>();
    final unit = context.select<AuthViewModel, WeightUnit>((a) => a.user?.profile.units ?? WeightUnit.kg);
    final s = vm.view;
    final text = Theme.of(context).textTheme;

    if (vm.loading && s == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (s == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(icon: Icons.search_off, title: 'Workout not found', message: 'It may have been deleted on another device.'),
      );
    }

    return PopScope(
      canPop: !vm.editing,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop &&
            await confirmDialog(context, title: 'Discard changes?', message: 'Your edits will be lost.', confirmLabel: 'Discard')) {
          vm.cancelEditing();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(vm.editing ? 'Edit workout' : s.title),
          actions: vm.editing
              ? [
                  TextButton(onPressed: vm.cancelEditing, child: const Text('Cancel')),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: FilledButton(
                      key: const Key('save-session'),
                      onPressed: vm.loading ? null : () => _save(context, vm),
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                      child: const Text('Save'),
                    ),
                  ),
                ]
              : [
                  IconButton(key: const Key('edit-session'), tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: vm.startEditing),
                  IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context, vm)),
                ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            if (vm.error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: MessageBanner(message: vm.error!)),
            if (vm.editing) ...[
              TextFormField(
                key: const Key('session-title'),
                initialValue: s.title,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Title'),
                onChanged: vm.setTitle,
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: s.notes,
                maxLength: 500,
                maxLines: 3,
                minLines: 1,
                decoration: const InputDecoration(labelText: 'Notes'),
                onChanged: vm.setNotes,
              ),
              Text('Effort: ${s.effort ?? '–'}/10'),
              Slider(
                value: (s.effort ?? 5).toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                label: '${s.effort ?? 5}',
                onChanged: (v) => vm.setEffort(v.round()),
              ),
            ] else ...[
              Text('${Fmt.relativeDay(s.startedAt)} · ${Fmt.time(s.startedAt)}', style: text.bodyLarge),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: StatTile(icon: Icons.timer_outlined, value: Fmt.duration(s.duration), label: 'Duration')),
                const SizedBox(width: 10),
                Expanded(child: StatTile(icon: Icons.fitness_center, value: Fmt.volume(s.totalVolumeKg, unit), label: 'Volume')),
                const SizedBox(width: 10),
                Expanded(child: StatTile(icon: Icons.speed, value: s.effort == null ? '–' : '${s.effort}/10', label: 'Effort')),
              ]),
              if (s.notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(s.notes))),
              ],
            ],
            for (final entry in s.setsByExercise.entries) _ExerciseSets(sets: entry.value, unit: unit, editing: vm.editing),
          ],
        ),
      ),
    );
  }
}

class _ExerciseSets extends StatelessWidget {
  const _ExerciseSets({required this.sets, required this.unit, required this.editing});

  final List<LoggedSet> sets;
  final WeightUnit unit;
  final bool editing;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<SessionDetailViewModel>();
    final best = sets.fold<LoggedSet?>(null, (b, s) => b == null || s.estimatedOneRepMax > b.estimatedOneRepMax ? s : b);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(sets.first.exerciseName, trailing: MuscleChip(sets.first.muscle, dense: true)),
      Card(
        child: Column(children: [
          for (final (i, set) in sets.indexed)
            editing
                ? Padding(
                    key: ValueKey(set.id),
                    padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
                    child: Row(children: [
                      Text('Set ${i + 1}'),
                      const Spacer(),
                      SizedBox(
                        width: 80,
                        child: TextFormField(
                          initialValue: Fmt.weight(set.weightKg, unit, withUnit: false),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                          decoration: InputDecoration(isDense: true, suffixText: unit.label),
                          onChanged: (v) {
                            final w = double.tryParse(v.replaceAll(',', '.'));
                            if (w != null) vm.updateSet(set.id, weightKg: unit.toKg(w));
                          },
                        ),
                      ),
                      const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('×')),
                      SizedBox(
                        width: 64,
                        child: TextFormField(
                          initialValue: '${set.reps}',
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(isDense: true),
                          onChanged: (v) {
                            final r = int.tryParse(v);
                            if (r != null) vm.updateSet(set.id, reps: r);
                          },
                        ),
                      ),
                      const Padding(padding: EdgeInsets.only(left: 6), child: Text('reps')),
                      IconButton(tooltip: 'Remove set', onPressed: () => vm.removeSet(set.id), icon: const Icon(Icons.remove_circle_outline)),
                    ]),
                  )
                : ListTile(
                    dense: true,
                    leading: CircleAvatar(radius: 13, child: Text('${i + 1}', style: const TextStyle(fontSize: 12))),
                    title: Text('${Fmt.weight(set.weightKg, unit)} × ${set.reps}'),
                    trailing: set == best && set.estimatedOneRepMax > 0
                        ? Text('best · e1RM ${Fmt.weight(set.estimatedOneRepMax, unit)}',
                            style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600))
                        : null,
                  ),
        ]),
      ),
    ]);
  }
}
