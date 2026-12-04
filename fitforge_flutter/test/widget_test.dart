import 'package:fitforge/core/models/enums.dart';
import 'package:fitforge/core/theme/app_theme.dart';
import 'package:fitforge/core/widgets/muscle_heat_map.dart';
import 'package:fitforge/core/widgets/rest_timer_ring.dart';
import 'package:fitforge/core/widgets/set_logger_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget wrap(Widget child) => MaterialApp(theme: AppTheme.light(), home: Scaffold(body: Center(child: child)));

void main() {
  group('SetLoggerRow', () {
    testWidgets('reports typed weight in kg even when the user works in lb', (tester) async {
      double? kg;
      int? reps;
      await tester.pumpWidget(wrap(SetLoggerRow(
        setNumber: 1,
        weightKg: 0,
        reps: 0,
        completed: false,
        unit: WeightUnit.lb,
        onChanged: (w, r) => (kg = w, reps = r),
        onToggleComplete: () {},
      )));
      await tester.enterText(find.byKey(const Key('weight-1')), '100');
      await tester.enterText(find.byKey(const Key('reps-1')), '8');
      expect(kg, closeTo(45.36, 0.01));
      expect(reps, 8);
    });

    testWidgets('the done button is disabled until reps are entered', (tester) async {
      var toggled = 0;
      Widget row(int reps) => wrap(SetLoggerRow(
            setNumber: 1,
            weightKg: 60,
            reps: reps,
            completed: false,
            unit: WeightUnit.kg,
            onChanged: (_, _) {},
            onToggleComplete: () => toggled++,
          ));
      await tester.pumpWidget(row(0));
      await tester.tap(find.byKey(const Key('complete-1')));
      expect(toggled, 0);

      await tester.pumpWidget(row(10));
      await tester.tap(find.byKey(const Key('complete-1')));
      expect(toggled, 1);
    });
  });

  group('RestTimerRing', () {
    testWidgets('counts down and calls onFinished at zero', (tester) async {
      var finished = false;
      await tester.pumpWidget(wrap(RestTimerRing(duration: const Duration(seconds: 3), onFinished: () => finished = true)));
      expect(find.text('00:03'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text('00:02'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(finished, isTrue);
    });

    testWidgets('+15 s adds time and Skip finishes straight away', (tester) async {
      var finished = 0;
      await tester.pumpWidget(wrap(RestTimerRing(duration: const Duration(seconds: 10), onFinished: () => finished++)));
      await tester.tap(find.byKey(const Key('rest-add-15')));
      await tester.pump();
      expect(find.text('00:25'), findsOneWidget);
      await tester.tap(find.byKey(const Key('rest-skip')));
      await tester.pump();
      expect(finished, 1);
    });
  });

  group('MuscleHeatMap', () {
    testWidgets('tapping the chest and the back reports the right muscles', (tester) async {
      final tapped = <Muscle>[];
      await tester.pumpWidget(wrap(SizedBox(
        width: 400,
        height: 420,
        child: MuscleHeatMap(setsPerMuscle: const {Muscle.chest: 8}, onMuscleTap: tapped.add),
      )));
      final box = tester.getTopLeft(find.byType(MuscleHeatMap));
      // Design space is 200×210 scaled ×2: chest centre ≈ (40, 53), upper back ≈ (150, 60).
      await tester.tapAt(box + const Offset(80, 106));
      await tester.tapAt(box + const Offset(300, 120));
      expect(tapped, [Muscle.chest, Muscle.back]);
    });
  });
}
