import 'package:drift/drift.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';

// Row classes are suffixed with "Row" so they never clash with domain models.
// Enum columns store `Enum.name` (see MuscleId / Equipment: never rename).

@DataClassName('MuscleRow')
class Muscles extends Table {
  TextColumn get id => textEnum<MuscleId>()();
  TextColumn get svgId => text()();
  TextColumn get name => text()();
  TextColumn get side => textEnum<BodySide>()();
  IntColumn get sortOrder => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ExerciseRow')
class Exercises extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Stable key of built-in exercises (from assets/seed/exercises.json);
  /// null for custom exercises. Lets later app versions add/update seed data
  /// without duplicates.
  TextColumn get seedKey => text().nullable().unique()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get description => text().nullable()();
  TextColumn get equipment => textEnum<Equipment>()();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  /// Own video link (custom exercises), http(s) URL. Added in schema v2.
  TextColumn get videoUrl => text().nullable()();

  /// What is logged per set ([ExerciseTracking.name]). Added in schema v4.
  TextColumn get tracking => textEnum<ExerciseTracking>().withDefault(
    Constant(ExerciseTracking.weightReps.name),
  )();
}

@DataClassName('ExerciseMuscleRow')
@TableIndex(name: 'idx_exercise_muscles_muscle', columns: {#muscleId})
class ExerciseMuscles extends Table {
  IntColumn get exerciseId =>
      integer().references(Exercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get muscleId => textEnum<MuscleId>().references(Muscles, #id)();
  TextColumn get role => textEnum<MuscleRole>()();

  @override
  Set<Column<Object>> get primaryKey => {exerciseId, muscleId};
}

@DataClassName('WorkoutPlanRow')
class WorkoutPlans extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('PlanDayRow')
@TableIndex(name: 'idx_plan_days_plan', columns: {#planId})
class PlanDays extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get planId =>
      integer().references(WorkoutPlans, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  IntColumn get position => integer()();
}

@DataClassName('PlanExerciseRow')
@TableIndex(name: 'idx_plan_exercises_day', columns: {#planDayId})
@TableIndex(name: 'idx_plan_exercises_exercise', columns: {#exerciseId})
class PlanExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get planDayId =>
      integer().references(PlanDays, #id, onDelete: KeyAction.cascade)();
  IntColumn get exerciseId => integer().references(Exercises, #id)();
  IntColumn get position => integer()();
  IntColumn get targetSets => integer().withDefault(const Constant(3))();
  IntColumn get targetReps => integer().nullable()();
  RealColumn get targetWeight => real().nullable()();
  IntColumn get restSeconds => integer().withDefault(const Constant(90))();

  /// Timed exercises: target seconds per set. Added in schema v4.
  IntColumn get targetDurationSeconds => integer().nullable()();
}

@DataClassName('ScheduledWorkoutRow')
@TableIndex(name: 'idx_scheduled_workouts_date', columns: {#date})
class ScheduledWorkouts extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Local calendar day (midnight).
  DateTimeColumn get date => dateTime()();

  /// Time of day in minutes since midnight; null = no fixed time.
  IntColumn get timeOfDayMinutes => integer().nullable()();
  IntColumn get planDayId => integer().nullable().references(
    PlanDays,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get note => text().nullable()();
}

@DataClassName('WorkoutSessionRow')
@TableIndex(name: 'idx_workout_sessions_date', columns: {#date})
class WorkoutSessions extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Local calendar day (midnight) the session belongs to.
  DateTimeColumn get date => dateTime()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get planDayId => integer().nullable().references(
    PlanDays,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get note => text().nullable()();
}

@DataClassName('SetEntryRow')
@TableIndex(name: 'idx_set_entries_session', columns: {#sessionId})
@TableIndex(name: 'idx_set_entries_exercise', columns: {#exerciseId})
class SetEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId =>
      integer().references(WorkoutSessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get exerciseId => integer().references(Exercises, #id)();

  /// Order of the exercise within the session (0-based).
  IntColumn get exercisePosition => integer().withDefault(const Constant(0))();
  IntColumn get setNumber => integer()();
  IntColumn get reps => integer()();

  /// kg
  RealColumn get weight => real()();
  RealColumn get rpe => real().nullable()();
  BoolColumn get isWarmup => boolean().withDefault(const Constant(false))();

  /// When the set was ticked off; null = planned/prefilled, not done yet.
  DateTimeColumn get completedAt => dateTime().nullable()();

  /// Timed exercises: duration in seconds. Added in schema v4.
  IntColumn get durationSeconds => integer().nullable()();

  /// Cardio: distance in metres. Added in schema v4.
  IntColumn get distanceMeters => integer().nullable()();

  /// One-sided set (left/right only); null = both sides. Added in schema v5.
  TextColumn get side => textEnum<TrainedSide>().nullable()();
}

/// Simple key/value settings (theme, heatmap threshold, ...). Values are
/// stored as text; parsing/validation happens in `SettingsRepository`.
/// Added in schema v2.
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Body measurements (weight, body fat, circumferences): one value per
/// metric and day. Added in schema v3.
@DataClassName('BodyMeasurementRow')
@TableIndex(name: 'idx_body_measurements_date', columns: {#date})
class BodyMeasurements extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Local calendar day (midnight).
  DateTimeColumn get date => dateTime()();
  TextColumn get metric => textEnum<BodyMetric>()();
  RealColumn get value => real()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {date, metric},
  ];
}
