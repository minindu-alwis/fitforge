import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/navigation.dart';
import '../../../core/sync/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/sync_status_chip.dart';
import '../data/plan.dart';
import '../view_model/plans_view_model.dart';

class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _delete(PlansViewModel vm, Plan plan) async {
    final ok = await confirmDialog(context,
        title: 'Delete "${plan.name}"?', message: 'Past workouts from this plan stay in your history.');
    if (!ok) return;
    final deleted = await vm.delete(plan);
    if (deleted != null && mounted) {
      showSnack(context, 'Plan deleted', action: SnackBarAction(label: 'Undo', onPressed: () => vm.undoDelete(deleted)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PlansViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('Plans'), actions: const [SyncStatusChip(), SizedBox(width: 12)]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SearchBar(
            controller: _search,
            hintText: 'Search plans',
            leading: const Icon(Icons.search),
            trailing: [
              if (_search.text.isNotEmpty)
                IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _search.clear();
                    vm.search('');
                    setState(() {});
                  },
                ),
            ],
            onChanged: (q) {
              vm.search(q);
              setState(() {});
            },
            elevation: const WidgetStatePropertyAll(0),
          ),
        ),
        if (vm.error != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: MessageBanner(message: vm.error!)),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<SyncService>().syncNow(),
            child: vm.loading
                ? const Center(child: CircularProgressIndicator())
                : vm.plans.isEmpty
                    ? ListView(children: [
                        const SizedBox(height: 60),
                        EmptyState(
                          icon: Icons.event_note,
                          title: vm.query.isEmpty ? 'No plans yet' : 'No plans match "${vm.query}"',
                          message: vm.query.isEmpty ? 'Build a plan yourself or let the AI coach draft one for you.' : 'Try another name.',
                        ),
                      ])
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                        itemCount: vm.plans.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) => _PlanCard(
                          plan: vm.plans[i],
                          onOpen: () => AppNav.planDetail(context, vm.plans[i].id),
                          onEdit: () => AppNav.planEditor(context, plan: vm.plans[i]),
                          onDuplicate: () async {
                            await vm.duplicate(vm.plans[i]);
                            if (context.mounted) showSnack(context, 'Plan duplicated');
                          },
                          onToggleActive: () => vm.toggleActive(vm.plans[i]),
                          onDelete: () => _delete(vm, vm.plans[i]),
                        ),
                      ),
          ),
        ),
      ]),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.onOpen,
    required this.onEdit,
    required this.onDuplicate,
    required this.onToggleActive,
    required this.onDelete,
  });

  final Plan plan;
  final VoidCallback onOpen, onEdit, onDuplicate, onToggleActive, onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: plan.isActive ? BorderSide(color: scheme.primary, width: 2) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(plan.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  if (plan.isAi) const AiBadge(),
                  if (plan.isActive)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(6)),
                      child: Text('ACTIVE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: scheme.onPrimaryContainer)),
                    ),
                ]),
              ),
              PopupMenuButton<String>(
                tooltip: 'Plan options',
                onSelected: (v) => switch (v) {
                  'edit' => onEdit(),
                  'dup' => onDuplicate(),
                  'active' => onToggleActive(),
                  _ => onDelete(),
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit'))),
                  PopupMenuItem(
                      value: 'active',
                      child: ListTile(
                          leading: Icon(plan.isActive ? Icons.star : Icons.star_outline),
                          title: Text(plan.isActive ? 'Stop using' : 'Set as active'))),
                  const PopupMenuItem(value: 'dup', child: ListTile(leading: Icon(Icons.copy_outlined), title: Text('Duplicate'))),
                  PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                          leading: Icon(Icons.delete_outline, color: scheme.error),
                          title: Text('Delete', style: TextStyle(color: scheme.error)))),
                ],
              ),
            ]),
            Text('${plan.goal.label} · ${plan.days.length} days · ${plan.exerciseCount} exercises',
                style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final d in plan.days)
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: CircleAvatar(
                    backgroundColor: d.exercises.isEmpty ? scheme.outline : AppTheme.muscleColor(d.exercises.first.muscle),
                    radius: 6,
                  ),
                  label: Text(d.name),
                ),
            ]),
          ]),
        ),
      ),
    );
  }

}
