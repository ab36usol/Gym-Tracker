import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/achievement_repository.dart';
import 'package:gym_tracker/data/repositories/body_repository.dart';
import 'package:gym_tracker/data/repositories/schedule_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = createTestDatabase());
  tearDown(() => db.close());

  test('loads finished sessions with working sets only', () async {
    final bench = await seededExerciseId(db, 'bench_press');
    final repo = WorkoutRepository(db, clock: () => DateTime(2026, 12, 14, 18));
    final done = await repo.startSession(startedAt: DateTime(2026, 12, 14, 18));
    await repo.addSet(
      sessionId: done,
      exerciseId: bench,
      reps: 10,
      weight: 40,
      isWarmup: true,
    );
    await repo.addSet(sessionId: done, exerciseId: bench, reps: 8, weight: 80);
    await repo.addSet(
      sessionId: done,
      exerciseId: bench,
      reps: 8,
      weight: 80,
      completed: false,
    );
    await repo.finishSession(done, endedAt: DateTime(2026, 12, 14, 19));
    // A running session is ignored.
    final running = await repo.startSession(
      startedAt: DateTime(2026, 12, 16, 18),
    );
    await repo.addSet(
      sessionId: running,
      exerciseId: bench,
      reps: 5,
      weight: 90,
    );

    await BodyRepository(db).saveDay(DateTime(2026, 12, 1), const {
      BodyMetric.weight: 80,
      BodyMetric.waist: 85,
    });
    await ScheduleRepository(db).add(date: DateTime(2026, 12, 14));

    final input = await AchievementRepository(db).load(DateTime(2026, 12, 16));
    final session = input.sessions.single;
    expect(session.startedAt, DateTime(2026, 12, 14, 18));
    expect(session.duration, const Duration(hours: 1));
    expect(session.sets.map((s) => (s.reps, s.weight)), [(8, 80.0)]);
    expect(input.exerciseKeys[bench], 'bench_press');
    expect(input.exerciseMuscles[bench]![MuscleId.chest], MuscleRole.primary);
    expect(input.bodyEntries.map((e) => e.metric), [BodyMetric.weight]);
    expect(input.scheduled.single.date, DateTime(2026, 12, 14));
  });
}
