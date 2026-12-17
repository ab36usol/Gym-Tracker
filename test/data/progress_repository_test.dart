import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/progress_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/calculations/muscle_heatmap.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  late WorkoutRepository workouts;
  late ProgressRepository progress;
  late DateTime now;
  late int bench;
  late int pushdown;
  late int dips;

  setUp(() async {
    db = createTestDatabase();
    now = DateTime(2026, 12, 16, 18);
    workouts = WorkoutRepository(db, clock: () => now);
    progress = ProgressRepository(db);
    bench = await seededExerciseId(db, 'bench_press');
    pushdown = await seededExerciseId(db, 'triceps_pushdown');
    dips = await seededExerciseId(db, 'dips');
  });
  tearDown(() => db.close());

  Future<int> session(
    DateTime start,
    int exerciseId,
    List<(int reps, double weight)> sets, {
    bool warmupFirst = false,
  }) async {
    now = start;
    final s = await workouts.startSession();
    for (final (i, (reps, weight)) in sets.indexed) {
      await workouts.addSet(
        sessionId: s,
        exerciseId: exerciseId,
        reps: reps,
        weight: weight,
        isWarmup: warmupFirst && i == 0,
      );
    }
    return s;
  }

  group('session summaries', () {
    test('SQL aggregation matches the domain calculation', () async {
      final sets = [(10, 60.0), (8, 65.0), (5, 70.0), (12, 0.0), (1, 90.0)];
      final s = await session(DateTime(2026, 12, 16, 18), bench, sets);

      final summary =
          (await progress.watchSessionSummaries(bench).first).single;
      final expected = summarizeSession(
        sessionId: s,
        date: DateTime(2026, 12, 16),
        sets: [for (final (reps, weight) in sets) (reps: reps, weight: weight)],
      );
      expect(summary.sessionId, expected.sessionId);
      expect(summary.date, expected.date);
      expect(summary.maxWeight, expected.maxWeight);
      expect(
        summary.bestEstimatedOneRepMax,
        closeTo(expected.bestEstimatedOneRepMax, 1e-9),
      );
      expect(
        summary.bestEstimatedOneRepMax,
        closeTo(90, 1e-9), // the single (1 × 90 kg) is the best,
      );
      expect(summary.volume, closeTo(expected.volume, 1e-9));
      expect(summary.workingSets, 5);
    });

    test('warm-ups and uncompleted sets are excluded', () async {
      final s = await session(DateTime(2026, 12, 16, 18), bench, [
        (10, 100.0), // warm-up (excluded)
        (10, 60.0),
      ], warmupFirst: true);
      await workouts.addSet(
        sessionId: s,
        exerciseId: bench,
        reps: 10,
        weight: 200,
        completed: false,
      );
      final summary =
          (await progress.watchSessionSummaries(bench).first).single;
      expect(summary.maxWeight, 60);
      expect(summary.volume, 600);
      expect(summary.workingSets, 1);
    });

    test('since filters by session day; output is oldest first', () async {
      await session(DateTime(2026, 11, 1, 18), bench, [(10, 50.0)]);
      await session(DateTime(2026, 12, 1, 18), bench, [(10, 55.0)]);
      await session(DateTime(2026, 12, 15, 18), bench, [(10, 60.0)]);

      final all = await progress.watchSessionSummaries(bench).first;
      expect(all.map((s) => s.maxWeight), [50, 55, 60]);

      final recent = await progress
          .watchSessionSummaries(bench, since: DateTime(2026, 12, 1))
          .first;
      expect(recent.map((s) => s.maxWeight), [55, 60]);
    });
  });

  test('watchWeeklyProgress aggregates per week within range', () async {
    await session(DateTime(2026, 6, 1, 18), bench, [(10, 40.0)]); // > 3 months
    await session(DateTime(2026, 12, 7, 18), bench, [(10, 55.0)]); // Mon
    await session(DateTime(2026, 12, 14, 18), bench, [(10, 60.0)]); // Mon
    await session(DateTime(2026, 12, 16, 18), bench, [(5, 70.0)]); // Wed

    final weeks = await progress
        .watchWeeklyProgress(
          bench,
          ProgressRange.threeMonths,
          now: DateTime(2026, 12, 16, 20),
        )
        .first;
    expect(weeks.map((w) => w.weekStart), [
      DateTime(2026, 12, 7),
      DateTime(2026, 12, 14),
    ]);
    expect(weeks.last.maxWeight, 70);
    expect(weeks.last.volume, 600 + 350);
    expect(weeks.last.sessions, 2);
  });

  test('watchPersonalRecords', () async {
    await session(DateTime(2026, 12, 1, 18), bench, [(10, 60.0)]); // e1RM 80
    await session(DateTime(2026, 12, 8, 18), bench, [
      (1, 75.0),
    ]); // e1RM = 75 (single)
    final records = await progress.watchPersonalRecords(bench).first;
    expect(records.heaviestWeight!.maxWeight, 75);
    expect(records.bestEstimatedOneRepMax!.bestEstimatedOneRepMax, 80);
    expect(records.highestVolume!.volume, 600);
  });

  group('watchTrainedMusclesOn (heatmap input)', () {
    test('returns muscles of distinct exercises trained that day', () async {
      final s = await session(DateTime(2026, 12, 16, 18), bench, [
        (10, 60.0),
        (10, 60.0),
      ]);
      await workouts.addSet(
        sessionId: s,
        exerciseId: pushdown,
        reps: 12,
        weight: 30,
      );
      await workouts.addSet(
        sessionId: s,
        exerciseId: dips,
        reps: 10,
        weight: 0,
      );
      // Other day -> ignored.
      await session(DateTime(2026, 12, 15, 18), pushdown, [(12, 30.0)]);

      final trained = await progress
          .watchTrainedMusclesOn(DateTime(2026, 12, 16, 9))
          .first;
      expect(trained.keys.toSet(), {bench, pushdown, dips});

      final heat = muscleHeatmapIntensity(trained);
      // chest: bench (P) + dips (P) = 2 points
      expect(heat[MuscleId.chest], closeTo(2 / 3, 1e-9));
      // triceps: bench (S 0.5) + pushdown (P 1) + dips (P 1) = 2.5 points
      expect(heat[MuscleId.triceps], closeTo(2.5 / 3, 1e-9));
      expect(heat.containsKey(MuscleId.quads), isFalse);
    });

    test('warm-up-only or unticked exercises do not count', () async {
      final s = await session(DateTime(2026, 12, 16, 18), bench, [
        (10, 40.0),
      ], warmupFirst: true);
      await workouts.addSet(
        sessionId: s,
        exerciseId: pushdown,
        reps: 12,
        weight: 30,
        completed: false,
      );
      final trained = await progress
          .watchTrainedMusclesOn(DateTime(2026, 12, 16))
          .first;
      expect(trained, isEmpty);
    });

    test('emits again when a set is logged', () async {
      now = DateTime(2026, 12, 16, 18);
      final s = await workouts.startSession();
      final stream = progress.watchTrainedMusclesOn(DateTime(2026, 12, 16));
      final expectation = expectLater(
        stream.map((m) => m.keys.toSet()),
        emitsThrough({bench}),
      );
      await workouts.addSet(
        sessionId: s,
        exerciseId: bench,
        reps: 5,
        weight: 80,
      );
      await expectation;
    });
  });

  test('watchTrainedExercises: most recent first, warm-ups ignored', () async {
    await session(DateTime(2026, 12, 1, 18), bench, [(10, 60)]);
    await session(DateTime(2026, 12, 8, 18), bench, [(8, 65)]);
    await session(DateTime(2026, 12, 10, 18), dips, [(10, 0)]);
    // Only a warm-up -> not trained.
    await session(DateTime(2026, 12, 12, 18), pushdown, [
      (10, 20),
    ], warmupFirst: true);

    final list = await progress.watchTrainedExercises().first;
    expect(list.map((t) => t.exerciseId), [dips, bench]);
    expect(list.last.sessionCount, 2);
    expect(list.last.lastTrained, DateTime(2026, 12, 8, 18));
  });

  test('bestBefore: best working set without the given set', () async {
    expect(await progress.bestBefore(bench, excludeSetId: -1), isNull);

    await session(DateTime(2026, 12, 10, 18), bench, [
      (10, 60),
      (8, 62.5),
    ], warmupFirst: true);
    final current = await workouts.startSession();
    final newSet = await workouts.addSet(
      sessionId: current,
      exerciseId: bench,
      reps: 5,
      weight: 70,
    );
    final open = await workouts.addSet(
      sessionId: current,
      exerciseId: bench,
      reps: 5,
      weight: 200,
      completed: false,
    );

    final best = (await progress.bestBefore(bench, excludeSetId: newSet))!;
    // Warm-up (first set) and the open set don't count.
    expect(best.maxWeight, 62.5);
    expect(best.bestOneRepMax, closeTo(79.17, 0.01));
    expect(open, isPositive);

    final withNew = (await progress.bestBefore(bench, excludeSetId: open))!;
    expect(withNew.maxWeight, 70);
  });

  test('bestBeforeSession: only trainings that started earlier', () async {
    final first = await session(DateTime(2026, 12, 1, 18), bench, [(8, 60)]);
    final second = await session(DateTime(2026, 12, 3, 18), bench, [
      (10, 50),
      (5, 70),
    ], warmupFirst: true);
    final later = await session(DateTime(2026, 12, 5, 18), bench, [(3, 90)]);

    expect(await progress.bestBeforeSession(first), isEmpty);

    final beforeSecond = await progress.bestBeforeSession(second);
    expect(beforeSecond.keys, [bench]);
    expect(beforeSecond[bench]!.maxWeight, 60);
    expect(beforeSecond[bench]!.bestOneRepMax, closeTo(76, 0.01));

    // Later sessions never count: the second training keeps its records.
    final beforeLater = await progress.bestBeforeSession(later);
    expect(beforeLater[bench]!.maxWeight, 70);
  });

  test('exercise loads since a time: per session and exercise, '
      'working sets only', () async {
    // Too old.
    await session(DateTime(2026, 12, 10, 18), bench, [(10, 60)]);
    // Two sessions in range; warm-up does not count.
    await session(DateTime(2026, 12, 14, 18), bench, [
      (10, 40),
      (8, 60),
      (8, 60),
    ], warmupFirst: true);
    final s = await session(DateTime(2026, 12, 15, 9), pushdown, [(12, 20)]);
    now = DateTime(2026, 12, 15, 9, 20);
    await workouts.addSet(
      sessionId: s,
      exerciseId: pushdown,
      reps: 12,
      weight: 20,
    );
    // Unticked set: no load.
    await workouts.addSet(
      sessionId: s,
      exerciseId: dips,
      reps: 10,
      weight: 0,
      completed: false,
    );

    final loads = await progress
        .watchExerciseLoadsSince(DateTime(2026, 12, 13))
        .first;
    loads.sort((a, b) => a.at.compareTo(b.at));
    expect(loads.map((l) => (l.exerciseId, l.sets, l.at)), [
      (bench, 2, DateTime(2026, 12, 14, 18)),
      (pushdown, 2, DateTime(2026, 12, 15, 9, 20)),
    ]);
  });

  test('timed sets: duration/distance aggregates and best values', () async {
    final running = await seededExerciseId(db, 'running');
    Future<int> run(DateTime start, List<(int, int?)> sets) async {
      now = start;
      final s = await workouts.startSession();
      for (final (seconds, meters) in sets) {
        await workouts.addSet(
          sessionId: s,
          exerciseId: running,
          reps: 0,
          weight: 0,
          durationSeconds: seconds,
          distanceMeters: meters,
        );
      }
      return s;
    }

    await run(DateTime(2026, 12, 14, 18), [(1500, 5000), (600, null)]);
    final second = await run(DateTime(2026, 12, 16, 18), [(1800, 6000)]);

    final summaries = await progress.watchSessionSummaries(running).first;
    expect(
      summaries.map(
        (s) => (
          s.maxDurationSeconds,
          s.totalDurationSeconds,
          s.maxDistanceMeters,
          s.totalDistanceMeters,
          s.volume,
        ),
      ),
      [(1500, 2100, 5000, 5000, 0.0), (1800, 1800, 6000, 6000, 0.0)],
    );
    final records = await progress.watchPersonalRecords(running).first;
    expect(records.longestDuration?.sessionId, second);
    expect(records.farthestDistance?.sessionId, second);

    final lastSet = (await workouts.getSessionDetails(second))!.sets.single;
    final before = await progress.bestBefore(running, excludeSetId: lastSet.id);
    expect(
      (before!.maxDurationSeconds, before.maxDistanceMeters),
      (1500, 5000),
    );
    final beforeSession = await progress.bestBeforeSession(second);
    expect(beforeSession[running]!.maxDurationSeconds, 1500);
  });
}
