import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/navigation.dart';
import '../../../core/models/enums.dart';
import '../../../core/sync/sync_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/sync_status_chip.dart';
import '../../auth/view_model/auth_view_model.dart';
import '../data/workout_session.dart';
import '../view_model/history_view_model.dart';

/// List of past workouts with search and date filters (all, this week, this month, custom range).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickRange(HistoryViewModel vm) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      initialDateRange: vm.customRange ?? DateTimeRange(start: now.subtract(const Duration(days: 30)), end: now),
    );
    if (range != null) await vm.setFilter(HistoryFilter.custom, range: range);
  }

  Future<void> _delete(HistoryViewModel vm, WorkoutSession s) async {
    final deleted = await vm.delete(s);
    if (deleted != null && mounted) {
      showSnack(context, 'Workout deleted', action: SnackBarAction(label: 'Undo', onPressed: () => vm.undoDelete(deleted)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HistoryViewModel>();
    final unit = context.select<AuthViewModel, WeightUnit>((a) => a.user?.profile.units ?? WeightUnit.kg);
    final scheme = Theme.of(context).colorScheme;
    final groups = vm.grouped;

    String rangeLabel() {
      final r = vm.customRange;
      return r == null ? 'Pick dates' : '${Fmt.day(r.start)} – ${Fmt.day(r.end)}';
    }

    return Scaffold(
      appBar: AppBar(title: const Text('History'), actions: const [SyncStatusChip(), SizedBox(width: 12)]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: SearchBar(
            controller: _search,
            hintText: 'Search workouts',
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
              for (final (f, label) in [(HistoryFilter.all, 'All'), (HistoryFilter.thisWeek, 'This week'), (HistoryFilter.thisMonth, 'This month')])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(label), selected: vm.filter == f, onSelected: (_) => vm.setFilter(f)),
                ),
              ChoiceChip(
                avatar: const Icon(Icons.date_range, size: 18),
                label: Text(vm.filter == HistoryFilter.custom ? rangeLabel() : 'Pick dates'),
                selected: vm.filter == HistoryFilter.custom,
                onSelected: (_) => _pickRange(vm),
              ),
            ],
          ),
        ),
        if (vm.sessions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text('${vm.sessions.length} workouts · ${Fmt.volume(vm.totalVolume, unit)} lifted',
                style: TextStyle(color: scheme.onSurfaceVariant)),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<SyncService>().syncNow(),
            child: vm.loading
                ? const Center(child: CircularProgressIndicator())
                : groups.isEmpty
                    ? ListView(children: const [
                        SizedBox(height: 60),
                        EmptyState(icon: Icons.history, title: 'No workouts here', message: 'Finished workouts show up here, even when you are offline.'),
                      ])
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        itemCount: groups.length,
                        itemBuilder: (context, i) {
                          final (day, sessions) = groups[i];
                          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 14, bottom: 6),
                              child: Text(Fmt.relativeDay(day), style: const TextStyle(fontWeight: FontWeight.w700)),
                            ),
                            for (final s in sessions)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Dismissible(
                                  key: ValueKey(s.id),
                                  direction: DismissDirection.endToStart,
                                  confirmDismiss: (_) => confirmDialog(context, title: 'Delete "${s.title}"?', message: 'This workout will be removed from your history.'),
                                  onDismissed: (_) => _delete(vm, s),
                                  background: Container(
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.only(right: 24),
                                    decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(16)),
                                    child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
                                  ),
                                  child: _SessionCard(session: s, unit: unit),
                                ),
                              ),
                          ]);
                        },
                      ),
          ),
        ),
      ]),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session, required this.unit});

  final WorkoutSession session;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final muscles = session.sets.map((s) => s.muscle).toSet().take(4);
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        onTap: () => AppNav.sessionDetail(context, session.id),
        title: Text(session.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${Fmt.time(session.startedAt)} · ${Fmt.duration(session.duration)} · ${session.completedSets.length} sets · '
                '${Fmt.volume(session.totalVolumeKg, unit)}'),
            const SizedBox(height: 6),
            Wrap(spacing: 4, runSpacing: 4, children: [for (final m in muscles) MuscleChip(m, dense: true)]),
          ]),
        ),
        trailing: session.effort == null
            ? const Icon(Icons.chevron_right)
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${session.effort}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                Text('effort', style: Theme.of(context).textTheme.labelSmall),
              ]),
      ),
    );
  }
}
