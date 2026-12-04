import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/enums.dart';
import '../../../core/sync/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../data/exercise.dart';
import '../view_model/exercises_view_model.dart';
import 'exercise_form_sheet.dart';

/// The exercise library. In normal mode it is a tab where you browse and manage custom
/// exercises; in [pickMode] it is opened from the plan editor or a workout to choose exercises.
class ExerciseLibraryScreen extends StatefulWidget {
  const ExerciseLibraryScreen({super.key, this.pickMode = false, this.multiple = true});

  final bool pickMode;
  final bool multiple;

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  final _search = TextEditingController();
  final List<Exercise> _picked = [];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _tap(Exercise e) {
    if (!widget.pickMode) {
      _showDetails(e);
      return;
    }
    if (!widget.multiple) {
      Navigator.pop(context, [e]);
      return;
    }
    setState(() => _picked.any((p) => p.id == e.id) ? _picked.removeWhere((p) => p.id == e.id) : _picked.add(e));
  }

  Future<void> _showDetails(Exercise e) async {
    final vm = context.read<ExercisesViewModel>();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              MuscleChip(e.muscle),
              Chip(visualDensity: VisualDensity.compact, avatar: Icon(e.equipment.icon, size: 16), label: Text(e.equipment.label)),
              if (!e.isCustom) const Chip(visualDensity: VisualDensity.compact, avatar: Icon(Icons.lock_outline, size: 16), label: Text('Built-in')),
            ]),
            const SizedBox(height: 12),
            Text(e.instructions.isEmpty ? 'No instructions added.' : e.instructions),
            if (e.isCustom) ...[
              const SizedBox(height: 20),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      await showExerciseForm(this.context, existing: e);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                    onPressed: () async {
                      final ok = await confirmDialog(context,
                          title: 'Delete ${e.name}?',
                          message: 'Plans that use it keep their copy of the name, and past workouts are not changed.');
                      if (!ok) return;
                      await vm.delete(e);
                      if (context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ),
              ]),
            ],
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ExercisesViewModel>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.pickMode ? 'Choose exercises' : 'Exercise library'),
        actions: [
          if (widget.pickMode && widget.multiple)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                key: const Key('pick-done'),
                onPressed: _picked.isEmpty ? null : () => Navigator.pop(context, _picked),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                child: Text(_picked.isEmpty ? 'Add' : 'Add ${_picked.length}'),
              ),
            ),
        ],
      ),
      // In the Library tab the + button belongs to HomeShell's Scaffold; in pick mode this route has its own.
      floatingActionButton: widget.pickMode
          ? FloatingActionButton(
              tooltip: 'Create custom exercise',
              heroTag: 'fab-pick',
              onPressed: () => showExerciseForm(context),
              child: const Icon(Icons.add),
            )
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: SearchBar(
            key: const Key('exercise-search'),
            controller: _search,
            hintText: 'Search ${vm.exercises.length} exercises',
            leading: const Icon(Icons.search),
            elevation: const WidgetStatePropertyAll(0),
            onChanged: vm.search,
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              FilterChip(label: const Text('My exercises'), selected: vm.customOnly, onSelected: (_) => vm.toggleCustomOnly()),
              const SizedBox(width: 8),
              for (final m in Muscle.values) ...[
                FilterChip(
                  label: Text(m.label),
                  selected: vm.muscle == m,
                  selectedColor: AppTheme.muscleColor(m).withValues(alpha: 0.25),
                  onSelected: (_) => vm.filterMuscle(m),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<SyncService>().syncNow(),
            child: vm.exercises.isEmpty && !vm.loading
                ? ListView(children: const [
                    SizedBox(height: 60),
                    EmptyState(
                      icon: Icons.search_off,
                      title: 'No exercises found',
                      message: 'Change the filters, or tap + to create your own exercise. Pull down to sync the library.',
                    ),
                  ])
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: vm.exercises.length,
                    itemBuilder: (context, i) {
                      final e = vm.exercises[i];
                      final picked = _picked.any((p) => p.id == e.id);
                      return ListTile(
                        key: Key('exercise-${e.id}'),
                        onTap: () => _tap(e),
                        leading: CircleAvatar(
                          backgroundColor: AppTheme.muscleColor(e.muscle).withValues(alpha: 0.15),
                          child: Icon(e.equipment.icon, color: AppTheme.muscleColor(e.muscle)),
                        ),
                        title: Text(e.name),
                        subtitle: Text('${e.muscle.label} · ${e.equipment.label}${e.isCustom ? ' · custom' : ''}'),
                        trailing: widget.pickMode && widget.multiple
                            ? Icon(picked ? Icons.check_circle : Icons.radio_button_unchecked,
                                color: picked ? scheme.primary : scheme.outline)
                            : (e.isCustom ? const Icon(Icons.person_outline) : null),
                      );
                    },
                  ),
          ),
        ),
      ]),
    );
  }
}
