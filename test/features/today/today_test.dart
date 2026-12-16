import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/plan_repository.dart';
import 'package:gym_tracker/data/repositories/schedule_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

// Test clock: Wed, 16 Dec 2026, 18:00.
void main() {
  late TestEnv env;
  setUp(() async => env = await createTestEnv());
  tearDown(() => env.dispose());

  Map<MuscleId, double> heatmap(WidgetTester tester) => tester
      .widget<MuscleMap>(find.byKey(const Key('todayMuscleMap')))
      .intensities;

  Future<int> logSession(
    DateTime start,
    List<int> exerciseIds, {
    bool finish = true,
    bool completed = true,
  }) async {
    final repo = WorkoutRepository(env.db, clock: () => start);
    final s = await repo.startSession();
    for (final id in exerciseIds) {
      await repo.addSet(
        sessionId: s,
        exerciseId: id,
        reps: 10,
        weight: 50,
        completed: completed,
      );
    }
    if (finish) {
      await repo.finishSession(
        s,
        endedAt: start.add(const Duration(hours: 1)),
        discardOpenSets: false,
      );
    }
    return s;
  }

  testWidgets('empty day: white body, explanation and start button', (
    tester,
  ) async {
    await pumpTestApp(tester, env);
    expect(find.text('Mittwoch, 16. Dezember 2026'), findsOneWidget);
    expect(find.text('Training starten'), findsOneWidget);
    expect(heatmap(tester), isEmpty);
    expect(find.textContaining('Noch nichts trainiert'), findsOneWidget);
    expect(find.text('Heute absolviert'), findsNothing);
  });

  group('with workouts', () {
    late int bench;

    setUp(() async {
      bench = await seededExerciseId(env.db, 'bench_press');
      final incline = await seededExerciseId(env.db, 'incline_bench_press');
      final dumbbell = await seededExerciseId(env.db, 'dumbbell_bench_press');
      final curl = await seededExerciseId(env.db, 'barbell_curl');
      // Yesterday: must not count.
      await logSession(DateTime(2026, 12, 15, 18), [curl]);
      // Today 07:00–08:00: bench twice (counts once) + incline.
      await logSession(DateTime(2026, 12, 16, 7), [bench, bench, incline]);
      // Unticked set today: does not count.
      await logSession(DateTime(2026, 12, 16, 12), [
        dumbbell,
      ], completed: false);
    });

    testWidgets('heatmap counts distinct exercises: 2 × chest primary', (
      tester,
    ) async {
      await pumpTestApp(tester, env);

      final i = heatmap(tester);
      expect(i[MuscleId.chest], closeTo(2 / 3, 1e-9));
      // Secondary 0,5 per exercise: 2 exercises -> 1 point -> 1/3.
      expect(i[MuscleId.frontDelts], closeTo(1 / 3, 1e-9));
      expect(i[MuscleId.triceps], closeTo(1 / 3, 1e-9));
      expect(i.containsKey(MuscleId.biceps), isFalse);
      expect(find.byKey(const Key('trainedMuscle_chest')), findsOneWidget);

      // Summary: 1 h, 3 sets, 1.500 kg, 2 distinct exercises.
      Text stat(String key) => tester.widget<Text>(find.byKey(Key(key)));
      expect(stat('summaryDuration').data, '2:00:00');
      expect(stat('summarySets').data, '3');
      expect(stat('summaryVolume').data, '1.500 kg');
      expect(stat('summaryExercises').data, '2');
    });
  });

  group('saturation', () {
    setUp(() async {
      final ids = [
        for (final key in [
          'bench_press',
          'incline_bench_press',
          'dumbbell_bench_press',
          'decline_bench_press',
        ])
          await seededExerciseId(env.db, key),
      ];
      await logSession(DateTime(2026, 12, 16, 7), ids);
    });

    testWidgets('3+ exercises make the muscle fully red', (tester) async {
      await pumpTestApp(tester, env);
      expect(heatmap(tester)[MuscleId.chest], 1.0);
    });
  });

  group('planned training and running workout', () {
    late int planned;
    late int freePlanned;

    setUp(() async {
      final bench = await seededExerciseId(env.db, 'bench_press');
      final plans = PlanRepository(env.db);
      final plan = await plans.createPlan('PPL');
      final push = await plans.addDay(plan, 'Push');
      await plans.addExercise(push, bench);
      final schedule = ScheduleRepository(env.db);
      planned = await schedule.add(
        date: DateTime(2026, 12, 16),
        timeOfDayMinutes: 18 * 60 + 30,
        planDayId: push,
      );
      freePlanned = await schedule.add(
        date: DateTime(2026, 12, 16),
        timeOfDayMinutes: 7 * 60,
      );
      // Morning free training -> the free entry is done.
      await logSession(DateTime(2026, 12, 16, 7), [bench]);
    });

    testWidgets('shows today\'s plan and starts it', (tester) async {
      await pumpTestApp(tester, env);
      expect(find.text('Heute geplant'), findsOneWidget);
      expect(find.text('PPL · Push'), findsOneWidget);
      expect(find.text('18:30 Uhr'), findsOneWidget);
      expect(find.text('07:00 Uhr · erledigt'), findsOneWidget);
      expect(find.byKey(Key('startScheduled_$freePlanned')), findsNothing);

      await tester.tap(find.byKey(Key('startScheduled_$planned')));
      await tester.pumpAndSettle();
      expect(find.text('Training – Push'), findsOneWidget);

      // Back on "Heute": running banner, no second start button.
      await tester.tap(find.byTooltip('Zurück'));
      await tester.pumpAndSettle();
      expect(find.text('Training läuft'), findsOneWidget);
      expect(find.text('Training fortsetzen'), findsOneWidget);
      expect(find.byKey(const Key('todayElapsed')), findsOneWidget);
      expect(find.byKey(Key('startScheduled_$planned')), findsNothing);
    });
  });
}
