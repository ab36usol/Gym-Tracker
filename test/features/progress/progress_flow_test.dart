import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;
  setUp(() async => env = await createTestEnv());
  tearDown(() => env.dispose());

  /// Opens the progress tab; [perExercise] switches from the overview
  /// (default view) to the per-exercise charts.
  Future<void> openProgress(
    WidgetTester tester, {
    Size? size,
    bool perExercise = true,
  }) async {
    await pumpTestApp(tester, env, size: size ?? const Size(400, 2600));
    await tapTab(tester, 'Fortschritt');
    if (perExercise) {
      await tester.tap(find.byKey(const Key('progressView_exercise')));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('overview without data: explanation', (tester) async {
    await openProgress(tester, perExercise: false);
    expect(find.text('Noch keine Trainings'), findsOneWidget);
  });

  testWidgets('without data: explanation instead of charts', (tester) async {
    await openProgress(tester);
    expect(find.text('Noch keine Trainingsdaten'), findsOneWidget);
  });

  group('with little training data', () {
    setUp(() async {
      final bench = await seededExerciseId(env.db, 'bench_press');
      final start = env.clock.now().subtract(const Duration(days: 2));
      final repo = WorkoutRepository(env.db, clock: () => start);
      final s = await repo.startSession();
      await repo.addSet(sessionId: s, exerciseId: bench, reps: 8, weight: 60);
      await repo.finishSession(s, endedAt: start.add(const Duration(hours: 1)));
    });

    testWidgets('overview: Enjoyer title needs more trainings', (tester) async {
      await openProgress(tester, perExercise: false);
      expect(find.byKey(const Key('enjoyerPending')), findsOneWidget);
      expect(find.textContaining('Noch 2 Trainings'), findsOneWidget);
      expect(find.byKey(const Key('enjoyerMuscle')), findsNothing);
    });
  });

  group('with training data', () {
    late int bench;
    late int squat;

    Future<void> logSession(
      DateTime start,
      int exerciseId,
      List<(int, double)> sets, {
      bool warmupFirst = false,
    }) async {
      final repo = WorkoutRepository(env.db, clock: () => start);
      final s = await repo.startSession();
      for (final (i, (reps, weight)) in sets.indexed) {
        await repo.addSet(
          sessionId: s,
          exerciseId: exerciseId,
          reps: reps,
          weight: weight,
          isWarmup: warmupFirst && i == 0,
        );
      }
      await repo.finishSession(s, endedAt: start.add(const Duration(hours: 1)));
    }

    setUp(() async {
      bench = await seededExerciseId(env.db, 'bench_press');
      squat = await seededExerciseId(env.db, 'squat');
      // Weekly best e1RM: 80 → 82,3 → 83,3 (record) → 81,7.
      await logSession(DateTime(2026, 11, 25, 18), bench, [(10, 60)]);
      await logSession(DateTime(2026, 12, 1, 18), squat, [(5, 100)]);
      await logSession(DateTime(2026, 12, 2, 18), bench, [(8, 65)]);
      await logSession(DateTime(2026, 12, 9, 18), bench, [
        (5, 40),
        (10, 62.5),
      ], warmupFirst: true);
      await logSession(DateTime(2026, 12, 15, 18), bench, [(5, 70)]);
    });

    testWidgets('chart metrics, 1RM estimate with formula, ideal weight, '
        'records and plain sets', (tester) async {
      await openProgress(tester);

      // Latest trained exercise is preselected.
      expect(
        find.descendant(
          of: find.byKey(const Key('progressExercisePicker')),
          matching: find.text('Bankdrücken'),
        ),
        findsOneWidget,
      );

      // e1RM chart (default metric).
      expect(find.text('81,7 kg'), findsWidgets);
      expect(
        tester.widget<Text>(find.byKey(const Key('chartChange'))).data,
        '+1,7 kg seit 23.11.2026',
      );

      // Personal 1RM estimate: best recent set 10 × 62,5 kg → 83,3 kg.
      expect(find.text('≈ 83,3 kg'), findsOneWidget);
      expect(find.textContaining('10 × 62,5 kg am 09.12.2026'), findsOneWidget);
      // 83,3 ÷ 1,4 = 59,5 → 60 kg for 12 reps.
      expect(find.text('ca. 60 kg × 12 Wdh.'), findsOneWidget);
      expect(find.textContaining('71 %'), findsOneWidget);

      await tester.tap(find.text('Wie wird das berechnet?'));
      await tester.pumpAndSettle();
      expect(
        find.text('1RM = Gewicht × (1 + Wiederholungen ÷ 30)'),
        findsOneWidget,
      );
      expect(
        find.text('Dein Satz: 62,5 kg × (1 + 10 ÷ 30) = 83,3 kg'),
        findsOneWidget,
      );
      expect(find.textContaining('83,3 ÷ 1,4 = 59,5 kg'), findsOneWidget);

      // Records and plain "reps × weight" history.
      expect(find.text('Bestes geschätztes 1RM'), findsOneWidget);
      expect(find.text('83,3 kg'), findsWidgets);

      // Other metrics.
      await tester.tap(find.byKey(const Key('metric_maxWeight')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('chartLatest'))).data,
        '70 kg',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('chartChange'))).data,
        '+10 kg seit 23.11.2026',
      );
      await tester.tap(find.byKey(const Key('metric_volume')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('chartLatest'))).data,
        '350 kg',
      );

      // Range switch keeps working.
      await tester.tap(find.text('Alles'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('chartLatest'))).data,
        '350 kg',
      );

      // Switch exercise.
      await tester.tap(find.byKey(const Key('progressExercisePicker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('progressExercise_$squat')));
      await tester.pumpAndSettle();
      expect(find.text('Kniebeuge'), findsWidgets);
      expect(
        tester.widget<Text>(find.byKey(const Key('chartLatest'))).data,
        '500 kg',
      );
      expect(find.byKey(const Key('chartChange')), findsNothing);
      expect(find.text('≈ 116,7 kg'), findsOneWidget);
    });

    testWidgets('overview: streak, totals, weekly chart, muscles, top '
        'exercises', (tester) async {
      await openProgress(tester, perExercise: false);

      expect(find.text('4 Wochen in Folge'), findsOneWidget);
      String stat(String key) => tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(Key(key)),
              matching: find.byType(Text),
            ),
          )
          .last
          .data!;
      expect(stat('statSessions'), '5');
      expect(stat('statDuration'), '5 h');
      expect(stat('statAvgDuration'), '1 h');
      expect(stat('statSets'), '5'); // warm-up not counted
      expect(find.byKey(const Key('weeklyChart')), findsOneWidget);
      expect(find.byKey(const Key('muscleSets_chest')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(Key('topExercise_$bench')),
          matching: find.text('4 Trainings · 4 Sätze'),
        ),
        findsOneWidget,
      );

      // All time: same five trainings.
      await tester.tap(find.byKey(const Key('dashboardRange_all')));
      await tester.pumpAndSettle();
      expect(stat('statSessions'), '5');

      // Tapping a top exercise opens its chart.
      await tester.ensureVisible(find.byKey(Key('topExercise_$squat')));
      await tester.tap(find.byKey(Key('topExercise_$squat')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('progressExercisePicker')),
          matching: find.text('Kniebeuge'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('overview: Enjoyer titles for favourite muscle and exercise', (
      tester,
    ) async {
      await openProgress(tester, perExercise: false);

      expect(
        find.descendant(
          of: find.byKey(const Key('enjoyerMuscle')),
          matching: find.text('Brust Enjoyer'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('enjoyerExercise')),
          matching: find.text('Bankdrücken Enjoyer'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Lieblingsübung · 4 Trainings · 4 Sätze'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('enjoyerPending')), findsNothing);

      // Tapping the favourite exercise opens its chart.
      await tester.tap(find.byKey(const Key('enjoyerExercise')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('progressExercisePicker')),
          matching: find.text('Bankdrücken'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('recent trainings list every set as "reps × weight"', (
      tester,
    ) async {
      await openProgress(tester);
      final warmup = find.text('A  5 × 40 kg');
      await tester.scrollUntilVisible(
        warmup,
        300,
        scrollable: pageScrollable(),
      );
      expect(warmup, findsOneWidget);
      expect(find.text('1.  10 × 62,5 kg'), findsOneWidget);
      expect(find.text('1.  5 × 70 kg'), findsOneWidget);
      expect(find.text('1RM ≈ 83,3 kg'), findsOneWidget);
    });

    testWidgets('exercise detail shows the estimate and opens the chart', (
      tester,
    ) async {
      await pumpTestApp(tester, env, size: const Size(400, 2600));
      await tapTab(tester, 'Übungen');
      await tester.enterText(find.byType(TextField), 'kniebeuge');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kniebeuge').last);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('strengthEstimate')), findsOneWidget);
      expect(find.text('≈ 116,7 kg'), findsOneWidget);
      // 116,7 ÷ 1,4 = 83,3 → 82,5 kg.
      expect(find.text('ca. 82,5 kg × 12 Wdh.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('showProgress')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('progressExercisePicker')),
          matching: find.text('Kniebeuge'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('wide window: chart and details side by side', (tester) async {
      await openProgress(tester, size: const Size(1280, 900));
      final chart = tester.getRect(find.byKey(const Key('chartLatest')));
      final estimate = tester.getRect(
        find.byKey(const Key('strengthEstimate')),
      );
      expect(estimate.left, greaterThan(chart.right));
    });
  });
}
