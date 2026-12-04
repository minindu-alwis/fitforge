import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/navigation.dart';
import '../../../core/models/enums.dart';
import '../../../core/sync/sync_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/muscle_heat_map.dart';
import '../../../core/widgets/sync_status_chip.dart';
import '../../auth/data/app_user.dart';
import '../../auth/view_model/auth_view_model.dart';
import '../view_model/dashboard_view_model.dart';

/// "Today": how this week is going at a glance, and one tap to start the next workout.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardViewModel>();
    final user = context.select<AuthViewModel, AppUser?>((a) => a.user);
    final unit = user?.profile.units ?? WeightUnit.kg;
    vm.weeklyTarget = user?.profile.weeklyTarget ?? 3; // the streak depends on the user's own target
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${Fmt.greeting()}, ${user?.firstName ?? ''}', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text(Fmt.dayYear(DateTime.now()), style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        ]),
        actions: [
          const SyncStatusChip(),
          IconButton(
            tooltip: 'Profile and settings',
            onPressed: () => AppNav.profile(context),
            icon: CircleAvatar(
              radius: 16,
              backgroundColor: scheme.primaryContainer,
              child: Text((user?.name ?? '?').characters.first.toUpperCase(),
                  style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await context.read<SyncService>().syncNow();
          await vm.load();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (vm.activeWorkout != null) _ResumeCard(vm: vm),
            _NextWorkoutCard(vm: vm, onOpenTab: onOpenTab),
            const SectionHeader('This week'),
            _WeekRow(days: vm.daysTrained, target: vm.weeklyTarget, done: vm.sessionsThisWeek),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.45,
              children: [
                StatTile(icon: Icons.fitness_center, value: Fmt.volume(vm.volumeThisWeek, unit), label: 'Volume lifted'),
                StatTile(icon: Icons.repeat, value: '${vm.setsThisWeek}', label: 'Sets completed', color: AppTheme.muscleColor(Muscle.back)),
                StatTile(icon: Icons.timer_outlined, value: Fmt.duration(vm.timeThisWeek), label: 'Time training', color: AppTheme.muscleColor(Muscle.abs)),
                StatTile(
                  icon: Icons.local_fire_department_outlined,
                  value: '${vm.weekStreak} wk',
                  label: 'Weekly streak',
                  color: AppTheme.warning,
                ),
              ],
            ),
            const SectionHeader('Muscles worked · last 7 days'),
            _HeatMapCard(vm: vm),
            const SectionHeader('Weekly volume'),
            _VolumeChart(values: vm.weeklyVolume, unit: unit),
            SectionHeader('Personal records', trailing: TextButton(onPressed: () => onOpenTab(3), child: const Text('History'))),
            if (vm.records.isEmpty)
              const Card(child: ListTile(leading: Icon(Icons.emoji_events_outlined), title: Text('Finish a workout to set your first record')))
            else
              Card(
                child: Column(children: [
                  for (final pr in vm.records)
                    ListTile(
                      leading: const Icon(Icons.emoji_events, color: AppTheme.warning),
                      title: Text(pr.exerciseName),
                      subtitle: Text('${Fmt.weight(pr.weightKg, unit)} × ${pr.reps} · ${Fmt.relativeDay(pr.date)}'),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(Fmt.weight(pr.estimatedOneRepMax, unit), style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text('est. 1RM', style: text.labelSmall),
                      ]),
                    ),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard({required this.vm});

  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final w = vm.activeWorkout!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MessageBanner(
        isError: false,
        icon: Icons.play_circle_outline,
        message: '"${w.title}" is still in progress (started ${Fmt.time(w.startedAt)}).',
        action: TextButton(
          onPressed: () async {
            await AppNav.liveWorkout(context, resume: w);
            await vm.load();
          },
          child: const Text('Resume'),
        ),
      ),
    );
  }
}

class _NextWorkoutCard extends StatelessWidget {
  const _NextWorkoutCard({required this.vm, required this.onOpenTab});

  final DashboardViewModel vm;
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final plan = vm.activePlan;
    final day = vm.nextPlanDay;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(colors: [scheme.primary, Color.lerp(scheme.primary, const Color(0xFFFFB347), 0.5)!]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(plan == null ? 'NO ACTIVE PLAN' : 'UP NEXT · ${plan.name.toUpperCase()}',
            style: text.labelMedium?.copyWith(color: scheme.onPrimary.withValues(alpha: 0.85), letterSpacing: 1.2)),
        const SizedBox(height: 6),
        Text(
          day?.name ?? 'Ready when you are',
          style: text.headlineSmall?.copyWith(color: scheme.onPrimary, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          day == null
              ? 'Pick a plan, ask the AI coach for one, or start an empty workout.'
              : '${day.exercises.length} exercises · ${day.totalSets} sets${day.focus.isEmpty ? '' : ' · ${day.focus}'}',
          style: TextStyle(color: scheme.onPrimary.withValues(alpha: 0.9)),
        ),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: [
          FilledButton.icon(
            key: const Key('start-workout'),
            style: FilledButton.styleFrom(backgroundColor: scheme.onPrimary, foregroundColor: scheme.primary, minimumSize: const Size(0, 44)),
            onPressed: () async {
              await AppNav.liveWorkout(context, plan: plan, day: day);
              await vm.load();
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(day == null ? 'Quick workout' : 'Start'),
          ),
          if (plan == null)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: scheme.onPrimary, side: BorderSide(color: scheme.onPrimary), minimumSize: const Size(0, 44)),
              onPressed: () => onOpenTab(2),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Ask AI coach'),
            ),
        ]),
      ]),
    );
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.days, required this.target, required this.done});

  final List<bool> days;
  final int target;
  final int done;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final today = DateTime.now().weekday - 1;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            Expanded(child: Text('$done of $target workouts', style: const TextStyle(fontWeight: FontWeight.w700))),
            Text(done >= target ? 'Target reached 🎉' : '${target - done} to go', style: TextStyle(color: scheme.onSurfaceVariant)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: (done / target).clamp(0, 1).toDouble(), minHeight: 8),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 7; i++)
                Column(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: days[i] ? scheme.primary : scheme.surfaceContainerHighest,
                      border: i == today ? Border.all(color: scheme.primary, width: 2) : null,
                    ),
                    child: days[i] ? Icon(Icons.check, size: 18, color: scheme.onPrimary) : null,
                  ),
                  const SizedBox(height: 4),
                  Text(labels[i], style: Theme.of(context).textTheme.labelSmall),
                ]),
            ],
          ),
        ]),
      ),
    );
  }
}

class _HeatMapCard extends StatelessWidget {
  const _HeatMapCard({required this.vm});

  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final sets = vm.muscleSets;
    final selected = vm.selectedMuscle;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          SizedBox(
            height: 230,
            child: MuscleHeatMap(setsPerMuscle: sets, selected: selected, onMuscleTap: vm.selectMuscle),
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              key: ValueKey(selected),
              selected == null
                  ? (sets.isEmpty ? 'No sets in the last 7 days yet' : 'Tap a muscle to see its sets')
                  : '${selected.label}: ${sets[selected] ?? 0} sets in the last 7 days',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      ),
    );
  }
}

class _VolumeChart extends StatelessWidget {
  const _VolumeChart({required this.values, required this.unit});

  final List<double> values;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = values.map(unit.fromKg).toList();
    final maxY = shown.fold<double>(0, (m, v) => v > m ? v : m);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 20, 16, 8),
        child: SizedBox(
          height: 180,
          child: maxY == 0
              ? Center(child: Text('Your weekly volume will appear here', style: TextStyle(color: scheme.onSurfaceVariant)))
              : BarChart(
                  BarChartData(
                    maxY: maxY * 1.2,
                    gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: maxY / 3),
                    borderData: FlBorderData(show: false),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                            BarTooltipItem(Fmt.volume(unit.toKg(rod.toY), unit), TextStyle(color: scheme.onInverseSurface)),
                        getTooltipColor: (_) => scheme.inverseSurface,
                      ),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 40,
                          interval: maxY / 3,
                          getTitlesWidget: (v, meta) => Text(v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0),
                              style: Theme.of(context).textTheme.labelSmall),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (v, meta) {
                            final weeksAgo = shown.length - 1 - v.toInt();
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(weeksAgo == 0 ? 'Now' : '-${weeksAgo}w', style: Theme.of(context).textTheme.labelSmall),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < shown.length; i++)
                        BarChartGroupData(x: i, barRods: [
                          BarChartRodData(
                            toY: shown[i],
                            width: 18,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                            color: i == shown.length - 1 ? scheme.primary : scheme.primary.withValues(alpha: 0.45),
                          ),
                        ]),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
