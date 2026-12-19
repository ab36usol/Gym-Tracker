import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';

part 'workout_models.freezed.dart';

@freezed
abstract class WorkoutSession with _$WorkoutSession {
  const factory WorkoutSession({
    required int id,

    /// Local calendar day (midnight) the session belongs to.
    required DateTime date,
    required DateTime startedAt,
    DateTime? endedAt,
    int? planDayId,
    String? note,
  }) = _WorkoutSession;

  const WorkoutSession._();

  bool get isFinished => endedAt != null;

  /// Duration so far ([now] for running sessions).
  Duration durationAt(DateTime now) => (endedAt ?? now).difference(startedAt);
}

/// One logged set.
@freezed
abstract class SetEntry with _$SetEntry {
  const factory SetEntry({
    required int id,
    required int sessionId,
    required int exerciseId,
    required int setNumber,
    required int reps,

    /// Weight in kg (0 for pure bodyweight).
    required double weight,
    double? rpe,
    @Default(false) bool isWarmup,

    /// Set when the set was ticked off. Only completed sets count for
    /// statistics, heatmap and records.
    DateTime? completedAt,

    /// Order of the exercise within the session (0-based).
    @Default(0) int exercisePosition,

    /// Timed exercises (plank, cardio): duration in seconds. Reps and
    /// weight are 0 for those sets.
    int? durationSeconds,

    /// Cardio: distance in metres (null = not logged).
    int? distanceMeters,

    /// One-sided set (null = both sides).
    TrainedSide? side,
  }) = _SetEntry;

  const SetEntry._();

  bool get isCompleted => completedAt != null;

  /// Counts for statistics: completed and not a warm-up.
  bool get isWorkingSet => isCompleted && !isWarmup;
}

/// A session together with its sets (sorted by exercise position/set number).
@freezed
abstract class WorkoutSessionDetails with _$WorkoutSessionDetails {
  const factory WorkoutSessionDetails({
    required WorkoutSession session,
    required List<SetEntry> sets,
  }) = _WorkoutSessionDetails;
}

/// The completed sets of ONE exercise within one session (exercise history).
@freezed
abstract class ExerciseHistoryEntry with _$ExerciseHistoryEntry {
  const factory ExerciseHistoryEntry({
    required WorkoutSession session,
    required List<SetEntry> sets,
  }) = _ExerciseHistoryEntry;
}
