import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../app/navigation.dart';
import '../../../core/models/enums.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../data/plan.dart';
import '../view_model/plan_editor_view_model.dart';

/// Create or edit a plan: name, goal, days, and the exercises in each day with their targets.
class PlanEditorScreen extends StatefulWidget {
  const PlanEditorScreen({super.key});

  @override
  State<PlanEditorScreen> createState() => _PlanEditorScreenState();
}

class _PlanEditorScreenState extends State<PlanEditorScreen> {
  late final TextEditingController _name;
  late final TextEditingController _notes;

  @override
  void initState() {
    super.initState();
    final plan = context.read<PlanEditorViewModel>().plan;
    _name = TextEditingController(text: plan.name);
    _notes = TextEditingController(text: plan.notes);
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final vm = context.read<PlanEditorViewModel>();
    final saved = await vm.save();
    if (!mounted) return;
    if (saved != null) {
      showSnack(context, vm.isNew ? 'Plan created' : 'Plan saved');
      Navigator.pop(context, saved);
    } else if (vm.error == null) {
      showSnack(context, 'Please fix the highlighted problems');
    }
  }

  Future<bool> _confirmDiscard() =>
      confirmDialog(context, title: 'Discard changes?', message: 'Your changes to this plan will be lost.', confirmLabel: 'Discard');

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PlanEditorViewModel>();
    final plan = vm.plan;

    return PopScope(
      canPop: !vm.dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(vm.isNew ? (vm.isNewFromAi ? 'Review AI plan' : 'New plan') : 'Edit plan'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                key: const Key('save-plan'),
                onPressed: vm.loading ? null : _save,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                child: const Text('Save'),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            if (vm.isNewFromAi)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: MessageBanner(
                  isError: false,
                  icon: Icons.auto_awesome,
                  message: 'This draft came from the AI coach. Check it, change anything you like, then save.',
                ),
              ),
            if (vm.error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: MessageBanner(message: vm.error!)),
            TextField(
              key: const Key('plan-name'),
              controller: _name,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: 'Plan name', hintText: 'e.g. Push Pull Legs', errorText: vm.nameError),
              onChanged: vm.setName,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<Goal>(
              isExpanded: true,
              initialValue: plan.goal,
              decoration: const InputDecoration(labelText: 'Goal'),
              items: [for (final g in Goal.values) DropdownMenuItem(value: g, child: Text('${g.label} – ${g.description}', overflow: TextOverflow.ellipsis))],
              onChanged: (g) => vm.setGoal(g!),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notes,
              maxLength: 500,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
              onChanged: vm.setNotes,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Use as my active plan'),
              subtitle: const Text('The dashboard suggests the next day from this plan'),
              value: plan.isActive,
              onChanged: vm.setActive,
            ),
            SectionHeader(
              'Training days (${plan.days.length}/7)',
              trailing: TextButton.icon(
                onPressed: plan.days.length >= 7 ? null : vm.addDay,
                icon: const Icon(Icons.add),
                label: const Text('Add day'),
              ),
            ),
            if (vm.daysError != null) MessageBanner(message: vm.daysError!),
            for (final (i, day) in plan.days.indexed) _DayEditor(index: i, day: day, error: vm.dayErrors[day.id]),
          ],
        ),
      ),
    );
  }
}

class _DayEditor extends StatelessWidget {
  const _DayEditor({required this.index, required this.day, this.error});

  final int index;
  final PlanDay day;
  final String? error;

  Future<void> _rename(BuildContext context) async {
    final vm = context.read<PlanEditorViewModel>();
    final name = TextEditingController(text: day.name);
    final focus = TextEditingController(text: day.focus);
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit day'),
        content: Form(
          key: key,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: name,
              autofocus: true,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Day name'),
              validator: (v) => Validators.name(v, label: 'Day name', min: 1, max: 40),
            ),
            TextFormField(
              controller: focus,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Focus (optional)', hintText: 'e.g. chest, shoulders'),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => key.currentState!.validate() ? Navigator.pop(context, true) : null, child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) vm.renameDay(index, name.text, focus: focus.text);
    name.dispose();
    focus.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.read<PlanEditorViewModel>();
    final scheme = Theme.of(context).colorScheme;
    final days = vm.plan.days.length;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: error != null ? BorderSide(color: scheme.error) : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: InkWell(
                onTap: () => _rename(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(day.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                      const SizedBox(width: 6),
                      Icon(Icons.edit, size: 16, color: scheme.onSurfaceVariant),
                    ]),
                    if (day.focus.isNotEmpty) Text(day.focus, style: TextStyle(color: scheme.onSurfaceVariant)),
                  ]),
                ),
              ),
            ),
            IconButton(tooltip: 'Move day up', onPressed: index == 0 ? null : () => vm.moveDay(index, index - 1), icon: const Icon(Icons.arrow_upward)),
            IconButton(
                tooltip: 'Move day down',
                onPressed: index == days - 1 ? null : () => vm.moveDay(index, index + 1),
                icon: const Icon(Icons.arrow_downward)),
            IconButton(
              tooltip: 'Remove day',
              onPressed: () async {
                if (day.exercises.isEmpty ||
                    await confirmDialog(context, title: 'Remove ${day.name}?', message: 'Its ${day.exercises.length} exercises will be removed.')) {
                  vm.removeDay(index);
                }
              },
              icon: Icon(Icons.delete_outline, color: scheme.error),
            ),
          ]),
          if (error != null) Text(error!, style: TextStyle(color: scheme.error)),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (from, to) => vm.moveExercise(index, from, to),
            children: [
              for (final (j, ex) in day.exercises.indexed)
                ListTile(
                  key: ValueKey('${day.id}-$j-${ex.exerciseId}'),
                  contentPadding: const EdgeInsets.only(right: 4),
                  leading: ReorderableDragStartListener(index: j, child: const Icon(Icons.drag_indicator)),
                  title: Text(ex.exerciseName),
                  subtitle: Text('${ex.sets} × ${ex.repsLabel} · rest ${ex.restSeconds}s'),
                  onTap: () async {
                    final updated = await showTargetsSheet(context, ex);
                    if (updated != null) vm.updateExercise(index, j, updated);
                  },
                  trailing: IconButton(
                    tooltip: 'Remove exercise',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => vm.removeExercise(index, j),
                  ),
                ),
            ],
          ),
          TextButton.icon(
            key: Key('add-exercise-$index'),
            onPressed: day.exercises.length >= 15
                ? null
                : () async {
                    final picked = await AppNav.pickExercises(context);
                    if (picked != null && picked.isNotEmpty) vm.addExercises(index, picked);
                  },
            icon: const Icon(Icons.add),
            label: const Text('Add exercises'),
          ),
        ]),
      ),
    );
  }
}

/// Bottom sheet to edit sets, rep range, rest time and notes for one exercise in a plan.
Future<PlanExercise?> showTargetsSheet(BuildContext context, PlanExercise ex) {
  return showModalBottomSheet<PlanExercise>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _TargetsSheet(ex: ex),
  );
}

class _TargetsSheet extends StatefulWidget {
  const _TargetsSheet({required this.ex});

  final PlanExercise ex;

  @override
  State<_TargetsSheet> createState() => _TargetsSheetState();
}

class _TargetsSheetState extends State<_TargetsSheet> {
  final _form = GlobalKey<FormState>();
  late final _sets = TextEditingController(text: '${widget.ex.sets}');
  late final _min = TextEditingController(text: '${widget.ex.repsMin}');
  late final _max = TextEditingController(text: '${widget.ex.repsMax}');
  late final _rest = TextEditingController(text: '${widget.ex.restSeconds}');
  late final _notes = TextEditingController(text: widget.ex.notes);

  @override
  void dispose() {
    for (final c in [_sets, _min, _max, _rest, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _num(TextEditingController c, String label, String? Function(String?) validator) => Expanded(
        child: TextFormField(
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: label),
          validator: validator,
          autovalidateMode: AutovalidateMode.onUserInteraction,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.ex.exerciseName, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Row(children: [
            _num(_sets, 'Sets', (v) => Validators.intRange(v, 1, 10, label: 'Sets')),
            const SizedBox(width: 12),
            _num(_min, 'Min reps', (v) => Validators.intRange(v, 1, 100, label: 'Reps')),
            const SizedBox(width: 12),
            _num(_max, 'Max reps', (v) {
              final base = Validators.intRange(v, 1, 100, label: 'Reps');
              if (base != null) return base;
              final min = int.tryParse(_min.text) ?? 0;
              return int.parse(v!) < min ? 'Must be ≥ min' : null;
            }),
          ]),
          const SizedBox(height: 12),
          Row(children: [_num(_rest, 'Rest (seconds)', (v) => Validators.intRange(v, 0, 600, label: 'Rest'))]),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notes,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Notes (optional)', hintText: 'e.g. pause at the bottom'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              if (!_form.currentState!.validate()) return;
              Navigator.pop(
                context,
                widget.ex.copyWith(
                  sets: int.parse(_sets.text),
                  repsMin: int.parse(_min.text),
                  repsMax: int.parse(_max.text),
                  restSeconds: int.parse(_rest.text),
                  notes: _notes.text.trim(),
                ),
              );
            },
            child: const Text('Done'),
          ),
        ]),
      ),
    );
  }
}
