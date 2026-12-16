import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

part 'calendar_models.freezed.dart';

/// A training entered in the calendar (planned, not yet performed).
@freezed
abstract class ScheduledWorkout with _$ScheduledWorkout {
  const factory ScheduledWorkout({
    required int id,

    /// Local midnight of the day.
    required DateTime date,

    /// Minutes since midnight; null = no fixed time.
    int? timeOfDayMinutes,
    int? planDayId,

    /// Display names of the linked plan day (null if none / deleted).
    String? planName,
    String? planDayName,
    String? note,
  }) = _ScheduledWorkout;
}

/// A performed (or running) workout with aggregated numbers for lists.
@freezed
abstract class SessionOverview with _$SessionOverview {
  const factory SessionOverview({
    required WorkoutSession session,
    String? planDayName,
    @Default(0) int exerciseCount,

    /// Completed working sets (no warm-ups).
    @Default(0) int workingSets,
    @Default(0) double volume,
  }) = _SessionOverview;
}
