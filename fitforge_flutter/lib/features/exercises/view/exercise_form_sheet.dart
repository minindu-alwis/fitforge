import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/enums.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../data/exercise.dart';
import '../view_model/exercises_view_model.dart';

/// Create or edit a custom exercise (record-entry form with validation).
Future<void> showExerciseForm(BuildContext context, {Exercise? existing}) {
  final vm = context.read<ExercisesViewModel>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ChangeNotifierProvider.value(value: vm, child: _ExerciseForm(existing: existing)),
  );
}

class _ExerciseForm extends StatefulWidget {
  const _ExerciseForm({this.existing});

  final Exercise? existing;

  @override
  State<_ExerciseForm> createState() => _ExerciseFormState();
}

class _ExerciseFormState extends State<_ExerciseForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _instructions = TextEditingController(text: widget.existing?.instructions);
  late Muscle _muscle = widget.existing?.muscle ?? Muscle.chest;
  late Equipment _equipment = widget.existing?.equipment ?? Equipment.dumbbell;
  String? _nameError;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _nameError = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final error = await context.read<ExercisesViewModel>().saveCustom(
          existing: widget.existing,
          name: _name.text,
          muscle: _muscle,
          equipment: _equipment,
          instructions: _instructions.text,
        );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _nameError = error;
    });
    if (error == null) {
      Navigator.pop(context);
      showSnack(context, widget.existing == null ? 'Exercise added' : 'Exercise updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.existing == null ? 'New exercise' : 'Edit exercise',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('exercise-name'),
              controller: _name,
              autofocus: widget.existing == null,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: 'Name', errorText: _nameError),
              validator: (v) => Validators.name(v, label: 'Exercise name', max: 80),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<Muscle>(
              isExpanded: true,
              initialValue: _muscle,
              decoration: const InputDecoration(labelText: 'Main muscle group'),
              items: [for (final m in Muscle.values) DropdownMenuItem(value: m, child: Text(m.label))],
              onChanged: (m) => setState(() => _muscle = m!),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<Equipment>(
              isExpanded: true,
              initialValue: _equipment,
              decoration: const InputDecoration(labelText: 'Equipment'),
              items: [
                for (final e in Equipment.values)
                  DropdownMenuItem(value: e, child: Row(children: [Icon(e.icon, size: 18), const SizedBox(width: 8), Text(e.label)])),
              ],
              onChanged: (e) => setState(() => _equipment = e!),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _instructions,
              maxLength: 1000,
              maxLines: 4,
              minLines: 2,
              decoration: const InputDecoration(labelText: 'How to do it (optional)'),
              validator: (v) => Validators.maxLength(v, 1000),
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('exercise-save'),
              onPressed: _saving ? null : _save,
              child: Text(widget.existing == null ? 'Add exercise' : 'Save changes'),
            ),
          ]),
        ),
      ),
    );
  }
}
