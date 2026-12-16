import 'package:gym_tracker/domain/muscles/muscle.dart';

/// Display intensity of a secondary muscle (light red).
const double kSecondaryMuscleIntensity = 1 / 3;

/// Tap cycle in the muscle picker: none → primary → secondary → none.
MuscleRole? nextMuscleRoleOnTap(MuscleRole? current) => switch (current) {
  null => MuscleRole.primary,
  MuscleRole.primary => MuscleRole.secondary,
  MuscleRole.secondary => null,
};

/// Returns a copy of [selection] after tapping [muscle].
Map<MuscleId, MuscleRole> toggleMuscle(
  Map<MuscleId, MuscleRole> selection,
  MuscleId muscle,
) {
  final next = nextMuscleRoleOnTap(selection[muscle]);
  return {
    for (final e in selection.entries)
      if (e.key != muscle) e.key: e.value,
    muscle: ?next,
  };
}

/// Intensities for showing an exercise's muscles like on gym machines:
/// primary = 1.0 (strong red), secondary = light red.
Map<MuscleId, double> roleIntensities(Map<MuscleId, MuscleRole> muscles) => {
  for (final MapEntry(key: m, value: role) in muscles.entries)
    m: switch (role) {
      MuscleRole.primary => 1.0,
      MuscleRole.secondary => kSecondaryMuscleIntensity,
    },
};
