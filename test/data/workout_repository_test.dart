import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  late WorkoutRepository repo;
  late DateTime now;
  late int bench;
  late int squat;

  setUp(() async {
    db = createTestDatabase();
    now = DateTime(2026, 12, 16, 18);
    repo = WorkoutRepository(db, clock: () => now);
    bench = await seededExerciseId(db, 'bench_press');
    squat = await seededExerciseId(db, 'squat');
  });
  tearDown(() => db.close());

  test('startSession sets day and start time, finishSession the end', () async {
    final id = await repo.startSession();
    var details = (await repo.getSessionDetails(id))!;
    expect(details.session.date, DateTime(2026, 12, 16));
    expect(details.session.startedAt, now);
    expect(details.session.isFinished, isFalse);

    now = DateTime(2026, 12, 16, 19, 15);
    await repo.finishSession(id);
    details = (await repo.getSessionDetails(id))!;
    expect(details.session.endedAt, now);
    expect(
      details.session.durationAt(now),
      const Duration(hours: 1, minutes: 15),
    );
  });

  test(
    'addSet numbers sets per exercise and stores them immediately',
    () async {
      final s = await repo.startSession();
      await repo.addSet(sessionId: s, exerciseId: bench, reps: 10, weight: 60);
      await repo.addSet(sessionId: s, exerciseId: bench, reps: 8, weight: 62.5);
      await repo.addSet(
        sessionId: s,
        exerciseId: squat,
        exercisePosition: 1,
        reps: 5,
        weight: 100,
      );

      final sets = (await repo.getSessionDetails(s))!.sets;
      expect(sets.map((x) => (x.exerciseId, x.setNumber)).toList(), [
        (bench, 1),
        (bench, 2),
        (squat, 1),
      ]);
      expect(sets[1].weight, 62.5);
      expect(sets.every((x) => x.isCompleted), isTrue);
    },
  );

  test('prefilled sets are not completed until ticked off', () async {
    final s = await repo.startSession();
    final setId = await repo.addSet(
      sessionId: s,
      exerciseId: bench,
      reps: 10,
      weight: 60,
      completed: false,
    );
    var set = (await repo.getSessionDetails(s))!.sets.single;
    expect(set.isCompleted, isFalse);

    await repo.setCompleted(setId, completed: true);
    set = (await repo.getSessionDetails(s))!.sets.single;
    expect(set.completedAt, now);
    expect(set.isWorkingSet, isTrue);
  });

  test('updateSet and deleteSet', () async {
    final s = await repo.startSession();
    final id = await repo.addSet(
      sessionId: s,
      exerciseId: bench,
      reps: 10,
      weight: 60,
    );
    await repo.updateSet(id, reps: 12, weight: 57.5, isWarmup: true);
    final set = (await repo.getSessionDetails(s))!.sets.single;
    expect((set.reps, set.weight, set.isWarmup), (12, 57.5, true));

    await repo.deleteSet(id);
    expect((await repo.getSessionDetails(s))!.sets, isEmpty);
  });

  test('lastPerformance returns sets of the latest earlier session', () async {
    now = DateTime(2026, 12, 9, 18);
    final older = await repo.startSession();
    await repo.addSet(
      sessionId: older,
      exerciseId: bench,
      reps: 10,
      weight: 55,
    );

    now = DateTime(2026, 12, 12, 18);
    final last = await repo.startSession();
    await repo.addSet(sessionId: last, exerciseId: bench, reps: 10, weight: 60);
    await repo.addSet(sessionId: last, exerciseId: bench, reps: 9, weight: 60);
    // Not completed -> ignored.
    await repo.addSet(
      sessionId: last,
      exerciseId: bench,
      reps: 1,
      weight: 999,
      completed: false,
    );

    now = DateTime(2026, 12, 16, 18);
    final current = await repo.startSession();
    await repo.addSet(
      sessionId: current,
      exerciseId: bench,
      reps: 3,
      weight: 70,
    );

    final prefill = await repo.lastPerformance(
      bench,
      excludeSessionId: current,
    );
    expect(prefill.map((s) => (s.reps, s.weight)).toList(), [
      (10, 60.0),
      (9, 60.0),
    ]);
    expect(await repo.lastPerformance(squat), isEmpty);
  });

  test(
    'findRunningSession finds the unfinished session (crash recovery)',
    () async {
      final done = await repo.startSession();
      await repo.finishSession(done);
      expect(await repo.findRunningSession(), isNull);

      final running = await repo.startSession();
      expect((await repo.findRunningSession())!.id, running);
    },
  );

  test('watchSessionDetails re-emits when sets change', () async {
    final s = await repo.startSession();
    final stream = repo.watchSessionDetails(s);
    final expectation = expectLater(
      stream.map((d) => d!.sets.length),
      emitsThrough(2),
    );
    await repo.addSet(sessionId: s, exerciseId: bench, reps: 10, weight: 60);
    await repo.addSet(sessionId: s, exerciseId: bench, reps: 10, weight: 60);
    await expectation;
  });

  test('watchSessionOverviewsBetween uses local days [from, to)', () async {
    now = DateTime(2026, 12, 15, 23, 30);
    await repo.startSession();
    now = DateTime(2026, 12, 16, 0, 15);
    await repo.startSession();
    now = DateTime(2026, 12, 17, 7);
    await repo.startSession();

    final sessions = await repo
        .watchSessionOverviewsBetween(
          DateTime(2026, 12, 16),
          DateTime(2026, 12, 17),
        )
        .first;
    expect(sessions.single.session.startedAt, DateTime(2026, 12, 16, 0, 15));
  });

  test('finishSession discards sets that were never ticked off', () async {
    final s = await repo.startSession();
    await repo.addSet(sessionId: s, exerciseId: bench, reps: 10, weight: 60);
    await repo.addSet(
      sessionId: s,
      exerciseId: bench,
      reps: 10,
      weight: 60,
      completed: false,
    );
    await repo.finishSession(s);
    final sets = (await repo.getSessionDetails(s))!.sets;
    expect(sets, hasLength(1));
    expect(sets.single.isCompleted, isTrue);
  });

  test('addPrefilledSets adds open sets with position', () async {
    final s = await repo.startSession();
    await repo.addPrefilledSets(
      sessionId: s,
      exerciseId: squat,
      exercisePosition: 2,
      sets: [
        const SetValues(reps: 5, weight: 100.0),
        const SetValues(reps: 5, weight: 105.0),
      ],
    );
    final sets = (await repo.getSessionDetails(s))!.sets;
    expect(sets.map((x) => (x.setNumber, x.weight, x.isCompleted)), [
      (1, 100.0, false),
      (2, 105.0, false),
    ]);
    expect(sets.every((x) => x.exercisePosition == 2), isTrue);
  });

  test('removeExerciseFromSession deletes only that exercise', () async {
    final s = await repo.startSession();
    await repo.addSet(sessionId: s, exerciseId: bench, reps: 10, weight: 60);
    await repo.addSet(sessionId: s, exerciseId: squat, reps: 5, weight: 100);
    await repo.removeExerciseFromSession(s, bench);
    final sets = (await repo.getSessionDetails(s))!.sets;
    expect(sets.single.exerciseId, squat);
  });

  test('watchRunningSession emits the open session, then null', () async {
    final s = await repo.startSession();
    final stream = repo.watchRunningSession();
    final expectation = expectLater(
      stream.map((x) => x?.id),
      emitsInOrder([s, null]),
    );
    await Future<void>.delayed(Duration.zero);
    await repo.finishSession(s);
    await expectation;
  });

  test(
    'insertWarmupSets puts open warm-ups before the existing sets',
    () async {
      final s = await repo.startSession();
      final first = await repo.addSet(
        sessionId: s,
        exerciseId: bench,
        reps: 8,
        weight: 80,
        completed: false,
      );
      await repo.insertWarmupSets(
        sessionId: s,
        exerciseId: bench,
        exercisePosition: 0,
        sets: const [(reps: 10, weight: 20.0), (reps: 5, weight: 60.0)],
      );
      final sets = (await repo.getSessionDetails(s))!.sets;
      expect(
        sets.map((e) => (e.setNumber, e.weight, e.isWarmup, e.isCompleted)),
        [
          (1, 20.0, true, false),
          (2, 60.0, true, false),
          (3, 80.0, false, false),
        ],
      );
      expect(sets.last.id, first);

      await repo.updateRpe(first, 8.5);
      expect((await repo.getSessionDetails(s))!.sets.last.rpe, 8.5);
      await repo.updateRpe(first, null);
      expect((await repo.getSessionDetails(s))!.sets.last.rpe, isNull);
    },
  );
}
