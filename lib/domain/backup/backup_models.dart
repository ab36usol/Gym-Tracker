import 'dart:convert';

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';

part 'backup_models.freezed.dart';
part 'backup_models.g.dart';

/// Identifies our backup files (first field in the JSON).
const String kBackupFormat = 'gym_tracker_backup';

/// Version of the backup FILE format (independent of the drift schema).
/// Bump when the structure changes; keep reading older versions.
/// v2: body measurements.
/// v3: timed exercises (exercise tracking, set duration/distance, plan
/// target duration).
const int kBackupFormatVersion = 4;

// All ids in a backup are the ids of the exporting database. They are only
// used to link records inside the file and are remapped on import.
// DateTimes are local time as ISO 8601 without zone ("2026-12-16T18:00:00.000").

@freezed
abstract class BackupData with _$BackupData {
  const factory BackupData({
    @Default(kBackupFormat) String format,
    @Default(kBackupFormatVersion) int version,
    required int schemaVersion,
    required DateTime exportedAt,
    @Default([]) List<BackupExercise> exercises,
    @Default([]) List<BackupPlan> plans,
    @Default([]) List<BackupScheduledWorkout> scheduled,
    @Default([]) List<BackupSession> sessions,
    @Default({}) Map<String, String> settings,

    /// Since format v2 (missing in v1 files = none).
    @Default([]) List<BackupBodyMeasurement> bodyMeasurements,
  }) = _BackupData;

  factory BackupData.fromJson(Map<String, dynamic> json) =>
      _$BackupDataFromJson(json);
}

@freezed
abstract class BackupExercise with _$BackupExercise {
  const factory BackupExercise({
    required int id,

    /// Built-in exercises are matched by this key on import.
    String? seedKey,
    required String name,
    String? description,
    required Equipment equipment,
    @Default(false) bool isCustom,
    @Default(false) bool isArchived,
    String? videoUrl,
    @Default({}) Map<MuscleId, MuscleRole> muscles,

    /// Since format v3 (missing = weight × reps).
    @Default(ExerciseTracking.weightReps) ExerciseTracking tracking,
  }) = _BackupExercise;

  factory BackupExercise.fromJson(Map<String, dynamic> json) =>
      _$BackupExerciseFromJson(json);
}

@freezed
abstract class BackupPlan with _$BackupPlan {
  const factory BackupPlan({
    required String name,
    String? note,
    required DateTime createdAt,
    @Default([]) List<BackupPlanDay> days,
  }) = _BackupPlan;

  factory BackupPlan.fromJson(Map<String, dynamic> json) =>
      _$BackupPlanFromJson(json);
}

@freezed
abstract class BackupPlanDay with _$BackupPlanDay {
  const factory BackupPlanDay({
    required int id,
    required String name,
    required int position,
    @Default([]) List<BackupPlanExercise> exercises,
  }) = _BackupPlanDay;

  factory BackupPlanDay.fromJson(Map<String, dynamic> json) =>
      _$BackupPlanDayFromJson(json);
}

@freezed
abstract class BackupPlanExercise with _$BackupPlanExercise {
  const factory BackupPlanExercise({
    required int exerciseId,
    required int position,
    required int targetSets,
    int? targetReps,
    double? targetWeight,
    required int restSeconds,

    /// Since format v3.
    int? targetDurationSeconds,
  }) = _BackupPlanExercise;

  factory BackupPlanExercise.fromJson(Map<String, dynamic> json) =>
      _$BackupPlanExerciseFromJson(json);
}

@freezed
abstract class BackupScheduledWorkout with _$BackupScheduledWorkout {
  const factory BackupScheduledWorkout({
    required DateTime date,
    int? timeOfDayMinutes,
    int? planDayId,
    String? note,
  }) = _BackupScheduledWorkout;

  factory BackupScheduledWorkout.fromJson(Map<String, dynamic> json) =>
      _$BackupScheduledWorkoutFromJson(json);
}

@freezed
abstract class BackupSession with _$BackupSession {
  const factory BackupSession({
    required DateTime date,
    required DateTime startedAt,
    DateTime? endedAt,
    int? planDayId,
    String? note,
    @Default([]) List<BackupSet> sets,
  }) = _BackupSession;

  factory BackupSession.fromJson(Map<String, dynamic> json) =>
      _$BackupSessionFromJson(json);
}

@freezed
abstract class BackupSet with _$BackupSet {
  const factory BackupSet({
    required int exerciseId,
    required int exercisePosition,
    required int setNumber,
    required int reps,
    required double weight,
    double? rpe,
    @Default(false) bool isWarmup,
    DateTime? completedAt,

    /// Since format v3.
    int? durationSeconds,
    int? distanceMeters,

    /// Since format v4.
    TrainedSide? side,
  }) = _BackupSet;

  factory BackupSet.fromJson(Map<String, dynamic> json) =>
      _$BackupSetFromJson(json);
}

@freezed
abstract class BackupBodyMeasurement with _$BackupBodyMeasurement {
  const factory BackupBodyMeasurement({
    required DateTime date,
    required BodyMetric metric,
    required double value,
  }) = _BackupBodyMeasurement;

  factory BackupBodyMeasurement.fromJson(Map<String, dynamic> json) =>
      _$BackupBodyMeasurementFromJson(json);
}

/// Thrown for files that are not (valid) backups. [message] is German and
/// can be shown to the user.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

String encodeBackup(BackupData data) =>
    const JsonEncoder.withIndent(' ').convert(data.toJson());

/// Parses and validates a backup file.
BackupData decodeBackup(String source) {
  final Object? json;
  try {
    json = jsonDecode(source);
  } on FormatException {
    throw const BackupFormatException(
      'Die Datei ist keine gültige JSON-Datei.',
    );
  }
  if (json is! Map<String, dynamic> || json['format'] != kBackupFormat) {
    throw const BackupFormatException(
      'Die Datei ist keine Sicherung dieser App.',
    );
  }
  final version = json['version'];
  if (version is! int || version > kBackupFormatVersion) {
    throw const BackupFormatException(
      'Die Sicherung stammt aus einer neueren App-Version. '
      'Bitte zuerst die App aktualisieren.',
    );
  }
  final BackupData data;
  try {
    data = BackupData.fromJson(json);
  } on Object {
    throw const BackupFormatException('Die Sicherung ist beschädigt.');
  }
  _checkReferences(data);
  return data;
}

/// All ids referenced by plans/sessions must exist in the file.
void _checkReferences(BackupData data) {
  final exerciseIds = {for (final e in data.exercises) e.id};
  final dayIds = {
    for (final p in data.plans)
      for (final d in p.days) d.id,
  };
  final ok =
      exerciseIds.length == data.exercises.length &&
      data.plans.every(
        (p) => p.days.every(
          (d) => d.exercises.every((e) => exerciseIds.contains(e.exerciseId)),
        ),
      ) &&
      data.sessions.every(
        (s) =>
            (s.planDayId == null || dayIds.contains(s.planDayId)) &&
            s.sets.every((set) => exerciseIds.contains(set.exerciseId)),
      ) &&
      data.scheduled.every(
        (s) => s.planDayId == null || dayIds.contains(s.planDayId),
      ) &&
      data.exercises.every((e) => e.name.trim().isNotEmpty);
  if (!ok) {
    throw const BackupFormatException('Die Sicherung ist beschädigt.');
  }
}

/// Number of records, shown before and after an import.
class BackupCounts {
  const BackupCounts({
    required this.customExercises,
    required this.plans,
    required this.sessions,
    required this.sets,
    required this.scheduled,
    this.bodyMeasurements = 0,
  });

  factory BackupCounts.of(BackupData data) => BackupCounts(
    customExercises: data.exercises.where((e) => e.isCustom).length,
    plans: data.plans.length,
    sessions: data.sessions.length,
    sets: data.sessions.fold(0, (sum, s) => sum + s.sets.length),
    scheduled: data.scheduled.length,
    bodyMeasurements: data.bodyMeasurements.length,
  );

  final int customExercises;
  final int plans;
  final int sessions;
  final int sets;
  final int scheduled;
  final int bodyMeasurements;
}
