import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = createTestDatabase());
  tearDown(() => db.close());

  test('creates all muscles from MuscleId', () async {
    final rows = await db.select(db.muscles).get();
    expect(rows.map((r) => r.id).toSet(), MuscleId.values.toSet());
    final chest = rows.firstWhere((r) => r.id == MuscleId.chest);
    expect(chest.svgId, 'chest');
    expect(chest.name, 'Brust');
    expect(chest.side, BodySide.front);
  });

  test('seeds the exercise library with muscles', () async {
    final exercises = await db.select(db.exercises).get();
    expect(exercises.length, greaterThanOrEqualTo(60));
    expect(exercises.every((e) => e.seedKey != null && !e.isCustom), isTrue);

    final benchId = await seededExerciseId(db, 'bench_press');
    final links = await (db.select(
      db.exerciseMuscles,
    )..where((m) => m.exerciseId.equals(benchId))).get();
    expect(
      {for (final l in links) l.muscleId: l.role},
      {
        MuscleId.chest: MuscleRole.primary,
        MuscleId.frontDelts: MuscleRole.secondary,
        MuscleId.triceps: MuscleRole.secondary,
      },
    );
  });

  test('seeding is idempotent and adds only missing exercises', () async {
    final before = await db.select(db.exercises).get();
    expect(await db.seedExercises(), 0);

    // Simulate an older install whose seed lacks one exercise.
    final squatId = await seededExerciseId(db, 'squat');
    await (db.delete(db.exercises)..where((e) => e.id.equals(squatId))).go();
    expect(await db.seedExercises(), 1);

    final after = await db.select(db.exercises).get();
    expect(after, hasLength(before.length));
  });

  test('foreign keys are enforced', () async {
    await expectLater(
      db
          .into(db.setEntries)
          .insert(
            SetEntriesCompanion.insert(
              sessionId: 999,
              exerciseId: 999,
              setNumber: 1,
              reps: 10,
              weight: 50,
            ),
          ),
      throwsA(isA<Exception>()),
    );
  });

  test('required indexes exist', () async {
    final rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name LIKE 'idx_%'",
        )
        .get();
    final names = rows.map((r) => r.read<String>('name')).toSet();
    expect(
      names,
      containsAll([
        'idx_set_entries_session',
        'idx_set_entries_exercise',
        'idx_workout_sessions_date',
        'idx_scheduled_workouts_date',
      ]),
    );
  });

  test('schema version is 4 (v2: settings, video links; v3: body data; v4: timed exercises)', () {
    expect(db.schemaVersion, 4);
  });

  test('database without seed loader starts with muscles only', () async {
    final empty = createTestDatabase(seed: false);
    addTearDown(empty.close);
    expect(await empty.select(empty.exercises).get(), isEmpty);
    expect(
      await empty.select(empty.muscles).get(),
      hasLength(MuscleId.values.length),
    );
  });

  test('deleting a session cascades to its sets', () async {
    final exerciseId = await seededExerciseId(db, 'bench_press');
    final sessionId = await db
        .into(db.workoutSessions)
        .insert(
          WorkoutSessionsCompanion.insert(
            date: DateTime(2026, 12, 16),
            startedAt: DateTime(2026, 12, 16, 18),
          ),
        );
    await db
        .into(db.setEntries)
        .insert(
          SetEntriesCompanion.insert(
            sessionId: sessionId,
            exerciseId: exerciseId,
            setNumber: 1,
            reps: 10,
            weight: 60,
            completedAt: Value(DateTime(2026, 12, 16, 18, 5)),
          ),
        );
    await (db.delete(
      db.workoutSessions,
    )..where((s) => s.id.equals(sessionId))).go();
    expect(await db.select(db.setEntries).get(), isEmpty);
  });
}
