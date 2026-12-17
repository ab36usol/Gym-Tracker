import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/plan_repository.dart';
import 'package:gym_tracker/data/repositories/schedule_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  late ScheduleRepository repo;
  late PlanRepository plans;
  late int pushDay;

  setUp(() async {
    db = createTestDatabase();
    repo = ScheduleRepository(db);
    plans = PlanRepository(db);
    final plan = await plans.createPlan('PPL');
    pushDay = await plans.addDay(plan, 'Push');
  });
  tearDown(() => db.close());

  test(
    'add stores the day only; getBetween joins plan names and sorts',
    () async {
      await repo.add(date: DateTime(2026, 12, 16, 14, 33), note: '  ');
      await repo.add(
        date: DateTime(2026, 12, 16),
        timeOfDayMinutes: 18 * 60,
        planDayId: pushDay,
        note: ' Brust ',
      );
      await repo.add(date: DateTime(2026, 12, 15), timeOfDayMinutes: 7 * 60);
      await repo.add(date: DateTime(2026, 12, 20)); // outside range

      final list = await repo
          .watchBetween(DateTime(2026, 12, 15), DateTime(2026, 12, 20))
          .first;
      expect(list, hasLength(3));
      expect(list.map((w) => w.date), [
        DateTime(2026, 12, 15),
        DateTime(2026, 12, 16),
        DateTime(2026, 12, 16),
      ]);
      final push = list[1];
      expect(push.timeOfDayMinutes, 18 * 60);
      expect(push.planName, 'PPL');
      expect(push.planDayName, 'Push');
      expect(push.note, 'Brust');
      expect(list[2].timeOfDayMinutes, isNull);
      expect(list[2].note, isNull);
    },
  );

  test('update and delete', () async {
    final id = await repo.add(date: DateTime(2026, 12, 16));
    final w =
        (await repo
                .watchBetween(DateTime(2026, 12, 16), DateTime(2026, 12, 17))
                .first)
            .single;

    await repo.update(
      w.copyWith(
        date: DateTime(2026, 12, 18, 9),
        timeOfDayMinutes: 600,
        planDayId: pushDay,
      ),
    );
    final moved =
        (await repo
                .watchBetween(DateTime(2026, 12, 18), DateTime(2026, 12, 19))
                .first)
            .single;
    expect(moved.id, id);
    expect(moved.date, DateTime(2026, 12, 18));
    expect(moved.planDayName, 'Push');

    expect(
      () => repo.update(moved.copyWith(timeOfDayMinutes: 24 * 60)),
      throwsArgumentError,
    );

    await repo.delete(id);
    expect(
      await repo.watchBetween(DateTime(2026), DateTime(2027)).first,
      isEmpty,
    );
  });

  test('deleting the plan keeps the entry as free training', () async {
    await repo.add(date: DateTime(2026, 12, 16), planDayId: pushDay);
    await plans.deleteDay(pushDay);
    final w =
        (await repo
                .watchBetween(DateTime(2026, 12, 16), DateTime(2026, 12, 17))
                .first)
            .single;
    expect(w.planDayId, isNull);
    expect(w.planDayName, isNull);
  });

  test('session overviews aggregate working sets only', () async {
    final bench = await seededExerciseId(db, 'bench_press');
    final squat = await seededExerciseId(db, 'squat');
    var now = DateTime(2026, 12, 16, 18);
    final workouts = WorkoutRepository(db, clock: () => now);

    final s1 = await workouts.startSession(planDayId: pushDay);
    await workouts.addSet(
      sessionId: s1,
      exerciseId: bench,
      reps: 5,
      weight: 40,
      isWarmup: true,
    );
    await workouts.addSet(
      sessionId: s1,
      exerciseId: bench,
      reps: 10,
      weight: 60,
    );
    await workouts.addSet(
      sessionId: s1,
      exerciseId: bench,
      reps: 8,
      weight: 62.5,
    );
    await workouts.addSet(
      sessionId: s1,
      exerciseId: squat,
      reps: 10,
      weight: 100,
      completed: false,
    );
    await workouts.finishSession(s1, discardOpenSets: false);

    now = DateTime(2026, 12, 17, 8);
    final running = await workouts.startSession();

    final list = await workouts
        .watchSessionOverviewsBetween(
          DateTime(2026, 12, 16),
          DateTime(2026, 12, 18),
        )
        .first;
    expect(list.map((o) => o.session.id), [s1, running]);
    final first = list.first;
    expect(first.planDayName, 'Push');
    expect(first.exerciseCount, 1);
    expect(first.workingSets, 2);
    expect(first.volume, 1100);
    expect(first.session.isFinished, isTrue);

    final second = list.last;
    expect(second.session.isFinished, isFalse);
    expect(second.workingSets, 0);
    expect(second.volume, 0);
    expect(second.planDayName, isNull);

    expect(
      await workouts
          .watchSessionOverviewsBetween(
            DateTime(2026, 12, 17),
            DateTime(2026, 12, 18),
          )
          .first,
      hasLength(1),
    );
  });
}
