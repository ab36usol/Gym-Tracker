import 'package:flutter/services.dart';
import 'package:gym_tracker/core/platform/app_paths.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/database/connection.dart';
import 'package:gym_tracker/data/repositories/achievement_repository.dart';
import 'package:gym_tracker/data/repositories/backup_repository.dart';
import 'package:gym_tracker/data/repositories/body_repository.dart';
import 'package:gym_tracker/data/repositories/exercise_repository.dart';
import 'package:gym_tracker/data/repositories/plan_repository.dart';
import 'package:gym_tracker/data/repositories/progress_repository.dart';
import 'package:gym_tracker/data/repositories/schedule_repository.dart';
import 'package:gym_tracker/data/repositories/settings_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/data/seed/seed_exercises.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.g.dart';

/// The single database instance. Override in tests with an in-memory DB.
@Riverpod(keepAlive: true)
AppDatabase appDatabase(Ref ref) {
  final db = AppDatabase(
    openAppDatabaseConnection(ref.watch(appPathsProvider)),
    seedLoader: () => rootBundle.loadString(kExerciseSeedAsset),
  );
  ref.onDispose(db.close);
  return db;
}

@Riverpod(keepAlive: true)
ExerciseRepository exerciseRepository(Ref ref) =>
    ExerciseRepository(ref.watch(appDatabaseProvider));

@Riverpod(keepAlive: true)
WorkoutRepository workoutRepository(Ref ref) => WorkoutRepository(
  ref.watch(appDatabaseProvider),
  clock: ref.watch(clockProvider).now,
);

@Riverpod(keepAlive: true)
PlanRepository planRepository(Ref ref) =>
    PlanRepository(ref.watch(appDatabaseProvider));

@Riverpod(keepAlive: true)
ScheduleRepository scheduleRepository(Ref ref) =>
    ScheduleRepository(ref.watch(appDatabaseProvider));

@Riverpod(keepAlive: true)
SettingsRepository settingsRepository(Ref ref) =>
    SettingsRepository(ref.watch(appDatabaseProvider));

@Riverpod(keepAlive: true)
BackupRepository backupRepository(Ref ref) =>
    BackupRepository(ref.watch(appDatabaseProvider));

/// Current user settings (defaults until loaded).
@Riverpod(keepAlive: true)
Stream<UserPreferences> preferences(Ref ref) =>
    ref.watch(settingsRepositoryProvider).watch();

@Riverpod(keepAlive: true)
ProgressRepository progressRepository(Ref ref) =>
    ProgressRepository(ref.watch(appDatabaseProvider));

@Riverpod(keepAlive: true)
BodyRepository bodyRepository(Ref ref) =>
    BodyRepository(ref.watch(appDatabaseProvider));

@Riverpod(keepAlive: true)
AchievementRepository achievementRepository(Ref ref) =>
    AchievementRepository(ref.watch(appDatabaseProvider));
