import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/backup_repository.dart';
import 'package:gym_tracker/data/repositories/exercise_repository.dart';
import 'package:gym_tracker/data/repositories/settings_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/backup/backup_models.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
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
    expect(data.sessions.single.sets, hasLength(3));
    expect(data.settings['theme_mode'], 'dark');
    final counts = BackupCounts.of(data);
    expect(
      [counts.customExercises, counts.plans, counts.sessions, counts.sets],
      [1, 1, 1, 3],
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
    expect(sets, hasLength(3));
    // Sets point to the right exercises in the TARGET database.
    final bench = await seededExerciseId(target, 'bench_press');
    expect(sets.where((s) => s.exerciseId == bench), hasLength(2));
    expect(sets.where((s) => s.exerciseId == custom.single.id).single.reps, 12);
    expect(
      await SettingsRepository(target).get(),
      const UserPreferences(
        themeMode: AppThemeMode.dark,
        defaultRestSeconds: 120,
      ),
    );
    // Built-in exercises are not duplicated.
    expect(
      await target.select(target.exercises).get(),
      hasLength((await source.select(source.exercises).get()).length),
    );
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
}
