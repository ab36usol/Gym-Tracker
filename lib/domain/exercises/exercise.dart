import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

part 'exercise.freezed.dart';

@freezed
abstract class Exercise with _$Exercise {
  const factory Exercise({
    required int id,
    required String name,
    required Equipment equipment,
    required Map<MuscleId, MuscleRole> muscles,
    String? description,
    @Default(false) bool isCustom,
    @Default(false) bool isArchived,

    /// Stable key of built-in exercises (null for custom ones); used to find
    /// the built-in exercise guide.
    String? seedKey,

    /// Own video link (custom exercises), normalized http(s) URL.
    String? videoUrl,

    /// What is logged per set (weight × reps, duration, cardio).
    @Default(ExerciseTracking.weightReps) ExerciseTracking tracking,
  }) = _Exercise;

  const Exercise._();

  Iterable<MuscleId> get primaryMuscles => muscles.entries
      .where((e) => e.value == MuscleRole.primary)
      .map((e) => e.key);

  Iterable<MuscleId> get secondaryMuscles => muscles.entries
      .where((e) => e.value == MuscleRole.secondary)
      .map((e) => e.key);
}
