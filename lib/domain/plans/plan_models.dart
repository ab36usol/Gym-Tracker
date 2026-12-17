import 'package:freezed_annotation/freezed_annotation.dart';

part 'plan_models.freezed.dart';

@freezed
abstract class WorkoutPlan with _$WorkoutPlan {
  const factory WorkoutPlan({
    required int id,
    required String name,
    String? note,

    /// Sorted by position.
    @Default(<PlanDay>[]) List<PlanDay> days,
  }) = _WorkoutPlan;
}

/// A training day of a plan, e.g. "Push".
@freezed
abstract class PlanDay with _$PlanDay {
  const factory PlanDay({
    required int id,
    required int planId,
    required String name,
    required int position,

    /// Sorted by position.
    @Default(<PlanExercise>[]) List<PlanExercise> exercises,
  }) = _PlanDay;
}

/// An exercise of a plan day with its targets.
@freezed
abstract class PlanExercise with _$PlanExercise {
  const factory PlanExercise({
    required int id,
    required int planDayId,
    required int exerciseId,
    required int position,
    @Default(3) int targetSets,

    /// null = take last time's reps.
    int? targetReps,

    /// kg; null = take last time's weight.
    double? targetWeight,
    @Default(90) int restSeconds,

    /// Timed exercises: target duration per set in seconds (null = take
    /// last time's duration).
    int? targetDurationSeconds,
  }) = _PlanExercise;
}
