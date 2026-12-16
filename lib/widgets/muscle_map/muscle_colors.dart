import 'dart:ui';

/// Untrained muscle (intensity 0).
const Color kMuscleColorNone = Color(0xFFFFFFFF);

/// "Hellrot": one exercise as primary (intensity 1/3) / secondary muscle.
const Color kMuscleColorLight = Color(0xFFF19C99);

/// "Kräftig rot": fully loaded (intensity 1.0) / primary muscle.
const Color kMuscleColorStrong = Color(0xFFC62828);

/// Intensity at which [kMuscleColorLight] is reached exactly
/// (= 1 primary exercise with the default threshold of 3).
const double kMuscleLightStop = 1 / 3;

/// Maps a load intensity (0.0–1.0, clamped) to a fill colour:
/// white → light red (at 1/3) → strong red (at 1.0).
Color muscleIntensityColor(double intensity) {
  final t = intensity.isNaN ? 0.0 : intensity.clamp(0.0, 1.0);
  if (t <= 0) return kMuscleColorNone;
  if (t <= kMuscleLightStop) {
    return Color.lerp(
      kMuscleColorNone,
      kMuscleColorLight,
      t / kMuscleLightStop,
    )!;
  }
  return Color.lerp(
    kMuscleColorLight,
    kMuscleColorStrong,
    (t - kMuscleLightStop) / (1 - kMuscleLightStop),
  )!;
}
