import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/navigation.dart';
import '../../../core/data/app_database.dart';
import '../../../core/widgets/common.dart';
import '../data/plan.dart';
import '../data/plan_repository.dart';

/// Read-only view of a plan, with a Start button for each day.
class PlanDetailScreen extends StatefulWidget {
  const PlanDetailScreen({super.key, required this.planId});

  final String planId;

  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends State<PlanDetailScreen> {
  Plan? _plan;
  bool _loading = true;
  late final _sub = context.read<AppDatabase>().changes.where((t) => t.contains(AppDatabase.tPlans)).listen((_) => _load());

  @override
  void initState() {
    super.initState();
    _sub; // start listening for edits made in the editor or pulled by sync
    _load();
  }

  Future<void> _load() async {
    final p = await context.read<PlanRepository>().getById(widget.planId);
    if (!mounted) return;
    setState(() {
      _plan = p;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final scheme = Theme.of(context).colorScheme;
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (plan == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(icon: Icons.search_off, title: 'Plan not found', message: 'It may have been deleted on another device.'),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(plan.name),
        actions: [
          IconButton(tooltip: 'Edit plan', icon: const Icon(Icons.edit_outlined), onPressed: () => AppNav.planEditor(context, plan: plan)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Chip(avatar: const Icon(Icons.flag_outlined, size: 18), label: Text(plan.goal.label)),
            Chip(avatar: const Icon(Icons.calendar_view_week, size: 18), label: Text('${plan.days.length} days / week')),
            if (plan.isAi) const AiBadge(label: 'AI generated'),
          ]),
          if (plan.notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(plan.notes))),
          ],
          for (final day in plan.days) ...[
            SectionHeader(
              day.name,
              trailing: FilledButton.tonalIcon(
                onPressed: day.exercises.isEmpty ? null : () => AppNav.liveWorkout(context, plan: plan, day: day),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Start'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              ),
            ),
            if (day.focus.isNotEmpty)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(day.focus, style: TextStyle(color: scheme.onSurfaceVariant))),
            Card(
              child: Column(children: [
                for (final (i, ex) in day.exercises.indexed)
                  ListTile(
                    leading: CircleAvatar(radius: 14, child: Text('${i + 1}')),
                    title: Text(ex.exerciseName),
                    subtitle: Text('${ex.sets} × ${ex.repsLabel} reps · rest ${ex.restSeconds}s${ex.notes.isEmpty ? '' : '\n${ex.notes}'}'),
                    isThreeLine: ex.notes.isNotEmpty,
                    trailing: MuscleChip(ex.muscle, dense: true),
                  ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
