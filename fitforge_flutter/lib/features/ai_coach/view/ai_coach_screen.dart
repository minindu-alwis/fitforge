import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/navigation.dart';
import '../../../core/models/enums.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../auth/view_model/auth_view_model.dart';
import '../data/ai_coach_repository.dart';
import '../view_model/ai_coach_view_model.dart';

/// AI Coach tab: describe your goal, schedule and equipment, and Gemini (on the server) drafts a
/// weekly plan using only exercises from your library. You review and edit it before it is saved.
class AiCoachScreen extends StatelessWidget {
  const AiCoachScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (context) => AiCoachViewModel(
          repository: context.read<AiCoachRepository>(),
          connectivity: context.read<ConnectivityService>(),
          profile: context.read<AuthViewModel>().user?.profile,
        ),
        child: const _AiCoachView(),
      );
}

class _AiCoachView extends StatelessWidget {
  const _AiCoachView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AiCoachViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Row(children: [Icon(Icons.auto_awesome, color: AppTheme.ai), SizedBox(width: 8), Text('AI Coach')])),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: vm.loading
            ? const _Generating(key: ValueKey('loading'))
            : vm.draft != null
                ? _DraftView(key: const ValueKey('draft'), draft: vm.draft!)
                : const _RequestForm(key: ValueKey('form')),
      ),
    );
  }
}

class _RequestForm extends StatelessWidget {
  const _RequestForm({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AiCoachViewModel>();
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      children: [
        Text('Tell the coach about your training and it will draft a weekly plan you can edit.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        if (!vm.online)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: MessageBanner(
              icon: Icons.cloud_off,
              isError: false,
              message: 'You are offline. The AI coach needs the internet, but all your saved plans work offline.',
            ),
          ),
        if (vm.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: MessageBanner(message: vm.error!)),
        const SectionHeader('Goal'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in Goal.values) ChoiceChip(label: Text(g.label), selected: vm.goal == g, onSelected: (_) => vm.setGoal(g)),
        ]),
        const SectionHeader('Experience'),
        SegmentedButton<Experience>(
          segments: [for (final e in Experience.values) ButtonSegment(value: e, label: Text(e.label))],
          selected: {vm.experience},
          onSelectionChanged: (s) => vm.setExperience(s.first),
        ),
        SectionHeader('Days per week: ${vm.daysPerWeek}'),
        Slider(value: vm.daysPerWeek.toDouble(), min: 2, max: 6, divisions: 4, label: '${vm.daysPerWeek}', onChanged: (v) => vm.setDays(v.round())),
        SectionHeader('Minutes per session: ${vm.minutesPerSession}'),
        Slider(
          value: vm.minutesPerSession.toDouble(),
          min: 20,
          max: 120,
          divisions: 20,
          label: '${vm.minutesPerSession}',
          onChanged: (v) => vm.setMinutes(v.round()),
        ),
        const SectionHeader('Equipment you have'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in Equipment.values.where((e) => e != Equipment.other))
            FilterChip(
              avatar: Icon(e.icon, size: 18),
              label: Text(e.label),
              selected: vm.equipment.contains(e),
              onSelected: (_) => vm.toggleEquipment(e),
            ),
        ]),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: vm.focus,
          maxLength: 200,
          decoration: const InputDecoration(labelText: 'Anything to focus on? (optional)', hintText: 'e.g. bigger arms, better posture'),
          onChanged: (v) => vm.focus = v,
        ),
        TextFormField(
          initialValue: vm.limitations,
          maxLength: 200,
          decoration: const InputDecoration(labelText: 'Injuries or limits? (optional)', hintText: 'e.g. sore lower back, no jumping'),
          onChanged: (v) => vm.limitations = v,
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const Key('ai-generate'),
          style: FilledButton.styleFrom(backgroundColor: AppTheme.ai),
          onPressed: vm.canGenerate ? vm.generate : null,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Generate my plan'),
        ),
        const SizedBox(height: 12),
        Text(
          'AI suggestions are general fitness guidance, not medical advice. Stop if anything hurts and check with a professional if you have an injury.',
          style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _Generating extends StatelessWidget {
  const _Generating({super.key});

  @override
  Widget build(BuildContext context) => const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox.square(dimension: 56, child: CircularProgressIndicator(color: AppTheme.ai, strokeWidth: 5)),
          SizedBox(height: 20),
          Text('Your coach is building the plan…', style: TextStyle(fontWeight: FontWeight.w600)),
          SizedBox(height: 4),
          Text('This can take up to a minute when the AI is busy.'),
        ]),
      );
}

class _DraftView extends StatelessWidget {
  const _DraftView({super.key, required this.draft});

  final AiPlanDraft draft;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<AiCoachViewModel>();
    final plan = draft.plan;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      children: [
        Row(children: [
          Expanded(child: Text(plan.name, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
          AiBadge(label: draft.isGemini ? 'Gemini' : 'Offline sample'),
        ]),
        const SizedBox(height: 6),
        if (plan.notes.isNotEmpty) Text(plan.notes),
        if (!draft.isGemini)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: MessageBanner(
              isError: false,
              icon: Icons.info_outline,
              message: 'The server has no Gemini key set, so this plan came from the built-in rule-based generator.',
            ),
          ),
        for (final w in draft.warnings)
          Padding(padding: const EdgeInsets.only(top: 8), child: MessageBanner(isError: false, icon: Icons.warning_amber, message: w)),
        for (final day in plan.days) ...[
          SectionHeader(day.name, trailing: Text(day.focus, style: text.bodySmall)),
          Card(
            child: Column(children: [
              for (final ex in day.exercises)
                ListTile(
                  dense: true,
                  title: Text(ex.exerciseName),
                  subtitle: Text('${ex.sets} × ${ex.repsLabel} · rest ${ex.restSeconds}s${ex.notes.isEmpty ? '' : ' · ${ex.notes}'}'),
                  trailing: MuscleChip(ex.muscle, dense: true),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const Key('ai-review-save'),
          onPressed: () async {
            final saved = await AppNav.planEditor(context, plan: plan, fromAi: true);
            if (saved != null) vm.clearDraft();
          },
          icon: const Icon(Icons.edit_note),
          label: const Text('Review and save'),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: vm.clearDraft, icon: const Icon(Icons.tune), label: const Text('Change answers'))),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: vm.online ? vm.generate : null,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ),
        ]),
      ],
    );
  }
}
