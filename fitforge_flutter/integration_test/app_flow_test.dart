import 'dart:io';

import 'package:fitforge/app/app.dart';
import 'package:fitforge/app/dependencies.dart';
import 'package:fitforge/core/models/enums.dart';
import 'package:fitforge/core/widgets/muscle_heat_map.dart';
import 'package:fitforge/features/history/data/workout_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:uuid/uuid.dart';

/// End-to-end test on a real Android device/emulator against the real Node API.
/// It walks through every screen (register, AI coach, plans CRUD, live workout, history edit,
/// exercise library, offline mode and sync) and takes the screenshots used in the report.
///
/// Run (backend on the host with `npm run dev:memory`):
///   flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_flow_test.dart \
///     --dart-define=API_BASE_URL=http://10.0.2.2:3000
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var shot = 0;

  Future<void> wait(WidgetTester t, [int ms = 600]) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> snap(WidgetTester t, String name) async {
    await wait(t, 500);
    shot++;
    await binding.takeScreenshot('${shot.toString().padLeft(2, '0')}-$name');
  }

  final vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();

  Future<void> tap(WidgetTester t, Finder f, {int ms = 700}) async {
    // Lazily built lists only create visible rows, so scroll until the target exists.
    if (f.evaluate().isEmpty && vertical.evaluate().isNotEmpty) {
      await t.scrollUntilVisible(f, 300, scrollable: vertical.first, maxScrolls: 30);
    }
    await t.ensureVisible(f.first);
    await t.pump();
    await t.tap(f.first);
    await wait(t, ms);
  }

  Future<void> waitFor(WidgetTester t, Finder f, {int seconds = 20}) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (f.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) throw TestFailure('Timed out waiting for $f');
      await t.pump(const Duration(milliseconds: 100));
    }
    await wait(t, 300);
  }

  Future<void> tab(WidgetTester t, String label) => tap(t, find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));

  testWidgets('FitForge full user journey', (t) async {
    await initializeDateFormatting();
    final deps = await AppDependencies.create(databasePath: 'fitforge_e2e_${DateTime.now().millisecondsSinceEpoch}.db');
    await deps.auth.logout(); // start signed out with an empty database
    await deps.connectivity.setForceOffline(false);
    if (Platform.isAndroid) await binding.convertFlutterSurfaceToImage();

    await t.pumpWidget(FitForgeApp(deps: deps));
    await waitFor(t, find.text('Welcome back'));
    await snap(t, 'login');

    // ---------- login validation + register ----------
    await tap(t, find.byKey(const Key('login-submit')));
    await snap(t, 'login-validation');

    await tap(t, find.text('Create an account'));
    await tap(t, find.byKey(const Key('register-submit')));
    await snap(t, 'register-validation');

    final email = 'minindu${DateTime.now().millisecondsSinceEpoch}@fitforge.app';
    await t.enterText(find.byKey(const Key('register-name')), 'Minindu Alwis');
    await t.enterText(find.byKey(const Key('register-email')), email);
    await t.enterText(find.byKey(const Key('register-password')), 'lift2026');
    await t.enterText(find.byKey(const Key('register-confirm')), 'lift2026');
    FocusManager.instance.primaryFocus?.unfocus();
    await wait(t);
    await snap(t, 'register-filled');
    await tap(t, find.byKey(const Key('register-submit')), ms: 1500);
    await waitFor(t, find.byKey(const Key('start-workout')));

    // Wait for the first sync to download the exercise library.
    final endSync = DateTime.now().add(const Duration(seconds: 20));
    while ((await deps.exercises.getAll()).isEmpty && DateTime.now().isBefore(endSync)) {
      await wait(t, 500);
    }
    expect((await deps.exercises.getAll()).length, greaterThan(40));
    await snap(t, 'dashboard-empty');

    // ---------- AI coach ----------
    await tab(t, 'AI Coach');
    await tap(t, find.text('Muscle gain'));
    await tap(t, find.text('Barbell'));
    await snap(t, 'ai-coach-form');
    await tap(t, find.byKey(const Key('ai-generate')), ms: 300);
    await waitFor(t, find.text('Offline sample'), seconds: 60);
    await snap(t, 'ai-coach-draft');
    await tap(t, find.byKey(const Key('ai-review-save')), ms: 1200);
    await snap(t, 'plan-editor-ai');
    await tap(t, find.text('Use as my active plan'));
    await tap(t, find.byKey(const Key('save-plan')), ms: 1500);

    // ---------- seed six weeks of history so the dashboard has real numbers ----------
    await _seedHistory(deps);
    await deps.sync.syncNow();

    // ---------- plans ----------
    await tab(t, 'Plans');
    await snap(t, 'plans-list');
    await tap(t, find.byKey(const Key('new-plan')), ms: 1200);
    await tap(t, find.byKey(const Key('save-plan')));
    await snap(t, 'plan-editor-validation');
    await t.enterText(find.byKey(const Key('plan-name')), 'Home dumbbell day');
    await tap(t, find.byKey(const Key('add-exercise-0')), ms: 1500);
    await t.enterText(find.byType(SearchBar), 'dumbbell');
    await wait(t, 800);
    await tap(t, find.byKey(const Key('exercise-ex-db-curl')));
    await tap(t, find.byKey(const Key('exercise-ex-db-rdl')));
    await snap(t, 'exercise-picker');
    await tap(t, find.byKey(const Key('pick-done')), ms: 1200);
    await snap(t, 'plan-editor-filled');
    await tap(t, find.byKey(const Key('save-plan')), ms: 1500);

    // Plan detail for the AI plan, then start its first day.
    await tap(t, find.textContaining('hypertrophy plan'), ms: 1200);
    await snap(t, 'plan-detail');
    await tap(t, find.text('Start'), ms: 2500);

    // ---------- live workout ----------
    await waitFor(t, find.byKey(const Key('finish-workout')));
    await t.enterText(find.byKey(const Key('weight-1')).first, '40');
    await t.enterText(find.byKey(const Key('reps-1')).first, '10');
    FocusManager.instance.primaryFocus?.unfocus();
    await wait(t);
    await tap(t, find.byKey(const Key('complete-1')), ms: 1500);
    await snap(t, 'rest-timer');
    await tap(t, find.byKey(const Key('rest-skip')));
    await t.enterText(find.byKey(const Key('weight-2')).first, '40');
    await t.enterText(find.byKey(const Key('reps-2')).first, '9');
    FocusManager.instance.primaryFocus?.unfocus();
    await wait(t);
    await tap(t, find.byKey(const Key('complete-2')), ms: 1200);
    await tap(t, find.byKey(const Key('rest-skip')));
    await snap(t, 'live-workout');
    await tap(t, find.byKey(const Key('finish-workout')));
    await snap(t, 'finish-dialog');
    await tap(t, find.byKey(const Key('confirm-finish')), ms: 1500);
    // Back on plan detail; return to the shell.
    await t.pageBack();
    await wait(t, 1000);

    // ---------- dashboard ----------
    await tab(t, 'Today');
    await wait(t, 1500);
    await snap(t, 'dashboard');
    await t.drag(find.byType(ListView).first, const Offset(0, -700));
    await wait(t, 800);
    final heat = find.byType(MuscleHeatMap);
    final size = t.getSize(heat);
    await t.tapAt(t.getTopLeft(heat) + Offset(size.width * 0.2, size.height * 0.25)); // chest
    await wait(t, 500);
    await snap(t, 'dashboard-heatmap');
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await snap(t, 'dashboard-records');

    // ---------- history ----------
    await tab(t, 'History');
    await snap(t, 'history');
    await tap(t, find.text('This week'));
    await snap(t, 'history-this-week');
    await tap(t, find.text('All'));
    await tap(t, find.text('Upper A'), ms: 1200);
    await snap(t, 'session-detail');
    await tap(t, find.byKey(const Key('edit-session')));
    await snap(t, 'session-edit');
    await t.enterText(find.byKey(const Key('session-title')), 'Upper A (edited)');
    await tap(t, find.byKey(const Key('save-session')), ms: 1200);
    await t.pageBack();
    await wait(t);

    // ---------- library ----------
    await tab(t, 'Library');
    await snap(t, 'library');
    await tap(t, find.widgetWithText(FilterChip, 'Chest'));
    await snap(t, 'library-chest');
    await tap(t, find.byTooltip('Create custom exercise'), ms: 1200);
    await tap(t, find.byKey(const Key('exercise-save')));
    await snap(t, 'exercise-form-validation');
    await t.enterText(find.byKey(const Key('exercise-name')), 'Landmine Press');
    await tap(t, find.byKey(const Key('exercise-save')), ms: 1200);

    // ---------- offline mode ----------
    await tab(t, 'Today');
    await tap(t, find.byTooltip('Profile and settings'), ms: 1200);
    await snap(t, 'profile');
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await wait(t);
    await tap(t, find.byKey(const Key('force-offline')));
    await snap(t, 'settings-offline-on');
    await t.pageBack();
    await wait(t);

    // Create a plan while offline: it is saved locally and queued.
    await tab(t, 'Plans');
    await tap(t, find.byKey(const Key('new-plan')), ms: 1200);
    await t.enterText(find.byKey(const Key('plan-name')), 'Plan made offline');
    await tap(t, find.byKey(const Key('add-exercise-0')), ms: 1500);
    await tap(t, find.byKey(const Key('exercise-ex-push-up')));
    await tap(t, find.byKey(const Key('pick-done')), ms: 1200);
    await tap(t, find.byKey(const Key('save-plan')), ms: 1500);
    await snap(t, 'plans-offline-pending');
    await tab(t, 'AI Coach');
    await snap(t, 'ai-coach-offline');

    // Back online: the queued change uploads automatically.
    await tab(t, 'Today');
    await tap(t, find.byTooltip('Profile and settings'), ms: 1200);
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await wait(t);
    await tap(t, find.byKey(const Key('force-offline')), ms: 3000);
    await t.pageBack();
    await wait(t, 2000);
    await tab(t, 'Plans');
    await snap(t, 'plans-synced');
    await tap(t, find.text('Synced'), ms: 1000);
    await snap(t, 'sync-details');

    expect(deps.sync.pendingCount, 0);
  });
}

/// Six weeks of realistic workouts (3–4 a week), so the charts, heat map and records have data.
Future<void> _seedHistory(AppDependencies deps) async {
  const uuid = Uuid();
  final upper = [
    ('ex-bench-press', 'Barbell Bench Press', Muscle.chest, 60.0),
    ('ex-bent-over-row', 'Barbell Bent-over Row', Muscle.back, 55.0),
    ('ex-db-shoulder-press', 'Seated Dumbbell Shoulder Press', Muscle.shoulders, 18.0),
    ('ex-db-curl', 'Dumbbell Curl', Muscle.biceps, 12.0),
  ];
  final lower = [
    ('ex-back-squat', 'Barbell Back Squat', Muscle.quads, 80.0),
    ('ex-rdl', 'Romanian Deadlift', Muscle.hamstrings, 70.0),
    ('ex-hip-thrust', 'Barbell Hip Thrust', Muscle.glutes, 80.0),
    ('ex-calf-raise', 'Standing Calf Raise', Muscle.calves, 0.0),
  ];
  final now = DateTime.now();
  for (var week = 5; week >= 0; week--) {
    final days = week == 0 ? [0, 2].where((d) => d < now.weekday - 1).toList() : [0, 2, 4];
    for (final (i, dayOffset) in days.indexed) {
      final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1 + 7 * week));
      final start = monday.add(Duration(days: dayOffset, hours: 18));
      final isUpper = i.isEven;
      final list = isUpper ? upper : lower;
      final progress = (5 - week) * 2.5;
      final sets = <LoggedSet>[];
      for (final (j, ex) in list.indexed) {
        for (var s = 0; s < 3; s++) {
          sets.add(LoggedSet(
            id: uuid.v4(),
            exerciseId: ex.$1,
            exerciseName: ex.$2,
            muscle: ex.$3,
            order: j * 3 + s,
            reps: 10 - s,
            weightKg: ex.$4 == 0 ? 0 : ex.$4 + progress,
          ));
        }
      }
      await deps.sessions.save(WorkoutSession(
        id: uuid.v4(),
        title: isUpper ? 'Upper A' : 'Lower A',
        startedAt: start.toUtc(),
        endedAt: start.add(const Duration(minutes: 55)).toUtc(),
        effort: 6 + (i % 3),
        sets: sets,
        updatedAt: DateTime.now().toUtc(),
      ));
    }
  }
}
