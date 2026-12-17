import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/backup_repository.dart';
import 'package:gym_tracker/data/repositories/body_repository.dart';
import 'package:gym_tracker/data/repositories/exercise_repository.dart';
import 'package:gym_tracker/data/repositories/settings_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/backup/backup_models.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';

import 'backup_sample.dart';
import 'test_database.dart';

void main() {
  late AppDatabase source;
  late AppDatabase target;
  final now = DateTime(2026, 12, 16, 18);

  setUp(() async {
    source = createTestDatabase();
    target = createTestDatabase();
    await fillBackupSample(source);
  });
  tearDown(() async {
    await source.close();
    await target.close();
  });

  Future<BackupData> exportViaFile(AppDatabase db) async => decodeBackup(
    encodeBackup(await BackupRepository(db).exportAll(now: now)),
  );

  test('export contains everything', () async {
    final data = await BackupRepository(source).exportAll(now: now);
    expect(data.schemaVersion, source.schemaVersion);
    expect(data.exportedAt, now);
    expect(
      data.exercises.where((e) => e.isCustom).single.videoUrl,
      'https://youtu.be/abc',
    );
    expect(
      data.exercises.singleWhere((e) => e.seedKey == 'squat').isArchived,
      isTrue,
    );
    expect(data.plans.single.days.map((d) => d.name), ['Push', 'Pull']);
    expect(data.plans.single.days.first.exercises, hasLength(2));
    expect(data.scheduled, hasLength(2));
    expect(data.sessions.single.sets, hasLength(5));
    expect(
      data.sessions.single.sets.map(
        (s) => (s.durationSeconds, s.distanceMeters),
      ),
      containsAll([(60, null), (1500, 5200)]),
    );
    expect(
      data.exercises.singleWhere((e) => e.seedKey == 'running').tracking,
      ExerciseTracking.cardio,
    );
    expect(
      data.plans.single.days.last.exercises.single.targetDurationSeconds,
      45,
    );
    expect(data.settings['theme_mode'], 'dark');
    expect(data.bodyMeasurements.map((m) => (m.date, m.metric, m.value)), [
      (DateTime(2026, 12, 10), BodyMetric.weight, 82.4),
      (DateTime(2026, 12, 10), BodyMetric.waist, 86.0),
      (DateTime(2026, 12, 16), BodyMetric.weight, 81.9),
    ]);
    final counts = BackupCounts.of(data);
    expect(
      [counts.customExercises, counts.plans, counts.sessions, counts.sets],
      [1, 1, 1, 5],
    );
  });

  test('round trip through a file restores identical data', () async {
    final original = await exportViaFile(source);
    await BackupRepository(target).importAll(original);
    final restored = await exportViaFile(target);
    expect(comparableBackup(restored), comparableBackup(original));
  });

  test('import remaps ids and replaces existing data', () async {
    // Target already has its own data (ids collide with the source ones).
    final exercises = ExerciseRepository(target);
    await exercises.createCustom(
      name: 'Alte Übung',
      equipment: Equipment.other,
      muscles: const {MuscleId.abs: MuscleRole.primary},
    );
    final workouts = WorkoutRepository(target, clock: () => now);
    final old = await workouts.startSession();
    await workouts.addSet(
      sessionId: old,
      exerciseId: await seededExerciseId(target, 'deadlift'),
      reps: 5,
      weight: 100,
    );
    await workouts.finishSession(old);

    await BackupRepository(target).importAll(await exportViaFile(source));

    final custom = await (target.select(
      target.exercises,
    )..where((e) => e.isCustom.equals(true))).get();
    expect(custom.map((e) => e.name), ['Meine Übung']);
    final sets = await target.select(target.setEntries).get();
    expect(sets, hasLength(5));
    // Sets point to the right exercises in the TARGET database.
    final bench = await seededExerciseId(target, 'bench_press');
    expect(sets.where((s) => s.exerciseId == bench), hasLength(2));
    expect(sets.where((s) => s.exerciseId == custom.single.id).single.reps, 12);
    expect(
      await SettingsRepository(target).get(),
      const UserPreferences(
        themeMode: AppThemeMode.dark,
        defaultRestSeconds: 120,
        weeklySetGoal: 10,
        reminderLeadMinutes: 30,
      ),
    );
    // Built-in exercises are not duplicated.
    expect(
      await target.select(target.exercises).get(),
      hasLength((await source.select(source.exercises).get()).length),
    );
  });

  test('import replaces body measurements', () async {
    final body = BodyRepository(target);
    await body.saveDay(DateTime(2026, 11, 1), const {BodyMetric.weight: 90});

    await BackupRepository(target).importAll(await exportViaFile(source));

    final values = await target.select(target.bodyMeasurements).get();
    expect(values.map((m) => m.value), unorderedEquals([82.4, 86.0, 81.9]));
  });

  test('duplicate measurements in a file: the last one wins', () async {
    final data = (await exportViaFile(source)).copyWith(
      bodyMeasurements: [
        BackupBodyMeasurement(
          date: DateTime(2026, 12, 1),
          metric: BodyMetric.weight,
          value: 80,
        ),
        BackupBodyMeasurement(
          date: DateTime(2026, 12, 1),
          metric: BodyMetric.weight,
          value: 81,
        ),
      ],
    );
    await BackupRepository(target).importAll(data);
    final values = await target.select(target.bodyMeasurements).get();
    expect(values.single.value, 81);
  });

  test('a failing import changes nothing', () async {
    final before = comparableBackup(await exportViaFile(target));
    final data = await exportViaFile(source);
    // Name too long for the database: fails in the middle of the import.
    final broken = data.copyWith(
      plans: [data.plans.single.copyWith(name: 'x' * 200)],
    );
    await expectLater(
      BackupRepository(target).importAll(broken),
      throwsA(anything),
    );
    expect(comparableBackup(await exportViaFile(target)), before);
  });

  test('unsafe video links from a file are dropped', () async {
    final data = await exportViaFile(source);
    final tampered = data.copyWith(
      exercises: [
        for (final e in data.exercises)
          e.isCustom ? e.copyWith(videoUrl: 'javascript:alert(1)') : e,
      ],
    );
    await BackupRepository(target).importAll(tampered);
    final custom = await (target.select(
      target.exercises,
    )..where((e) => e.isCustom.equals(true))).getSingle();
    expect(custom.videoUrl, isNull);
  });

  test('old files (v2): built-ins keep their tracking, plank reps become '
      'durations', () async {
    final data = await exportViaFile(source);
    // Like a file from before format v3: no tracking/duration fields, the
    // plank was logged as "reps = seconds".
    final legacy = data.copyWith(
      version: 2,
      exercises: [
        for (final e in data.exercises)
          e.copyWith(tracking: ExerciseTracking.weightReps),
      ],
      plans: [
        for (final p in data.plans)
          p.copyWith(
            days: [
              for (final d in p.days)
                d.copyWith(
                  exercises: [
                    for (final e in d.exercises)
                      e.targetDurationSeconds == null
                          ? e
                          : e.copyWith(
                              targetReps: e.targetDurationSeconds,
                              targetDurationSeconds: null,
                            ),
                  ],
                ),
            ],
          ),
      ],
      sessions: [
        for (final s in data.sessions)
          s.copyWith(
            sets: [
              for (final set in s.sets)
                set.durationSeconds == null
                    ? set
                    : set.copyWith(
                        reps: set.durationSeconds!,
                        durationSeconds: null,
                        distanceMeters: null,
                      ),
            ],
          ),
      ],
    );
    await BackupRepository(target)
        .importAll(decodeBackup(encodeBackup(legacy)));

    final plank = await seededExerciseId(target, 'plank');
    final row = await (target.select(
      target.exercises,
    )..where((e) => e.id.equals(plank))).getSingle();
    expect(row.tracking, ExerciseTracking.duration);
    final plankSet = await (target.select(
      target.setEntries,
    )..where((s) => s.exerciseId.equals(plank))).getSingle();
    expect((plankSet.reps, plankSet.durationSeconds), (0, 60));
    final target45 = await (target.select(
      target.planExercises,
    )..where((p) => p.exerciseId.equals(plank))).getSingle();
    expect((target45.targetReps, target45.targetDurationSeconds), (null, 45));
    // Weight sets stay untouched.
    final bench = await seededExerciseId(target, 'bench_press');
    final benchSets = await (target.select(
      target.setEntries,
    )..where((s) => s.exerciseId.equals(bench))).get();
    expect(benchSets.every((s) => s.durationSeconds == null), isTrue);
  });
}
