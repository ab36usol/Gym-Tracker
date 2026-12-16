import 'dart:math' as math;

import 'package:gym_tracker/domain/muscles/muscle.dart';

/// Points a muscle gets per distinct exercise where it is the primary muscle.
const double kPrimaryMusclePoints = 1;

/// Points a muscle gets per distinct exercise where it is a secondary muscle.
const double kSecondaryMusclePoints = 0.5;

/// Number of points at which a muscle is shown fully red (intensity 1.0).
/// Will become user-configurable in the settings later.
const double kDefaultHeatmapSaturationPoints = 3;

/// Raw points per muscle for the given exercises.
///
/// [musclesByExercise] maps each **distinct** exercise (by id) to its muscles,
/// so the same exercise done twice still counts once.
Map<MuscleId, double> muscleLoadPoints(
  Map<int, Map<MuscleId, MuscleRole>> musclesByExercise,
) {
  final points = <MuscleId, double>{};
  for (final muscles in musclesByExercise.values) {
    for (final MapEntry(key: muscle, value: role) in muscles.entries) {
      points[muscle] =
          (points[muscle] ?? 0) +
          switch (role) {
            MuscleRole.primary => kPrimaryMusclePoints,
            MuscleRole.secondary => kSecondaryMusclePoints,
          };
    }
  }
  return points;
}

/// Heatmap intensity 0.0–1.0 per muscle: `min(points / saturation, 1.0)`.
///
/// 0 = untrained (white), 1 exercise as primary ≈ light red,
/// ≥ [saturationPoints] points = fully red. Muscles without load are omitted.
Map<MuscleId, double> muscleHeatmapIntensity(
  Map<int, Map<MuscleId, MuscleRole>> musclesByExercise, {
  double saturationPoints = kDefaultHeatmapSaturationPoints,
}) {
  assert(saturationPoints > 0, 'saturationPoints must be > 0');
  return muscleLoadPoints(musclesByExercise).map(
    (muscle, points) =>
        MapEntry(muscle, math.min(points / saturationPoints, 1)),
  );
}
