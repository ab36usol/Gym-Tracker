import 'package:gym_tracker/domain/muscles/muscle.dart';

/// The six big muscle groups (Allrounder badge, weekly set goal,
/// recovery overview). Every [MuscleId] belongs to exactly one group.
const Map<String, Set<MuscleId>> kMuscleGroups = {
  'Brust': {MuscleId.chest},
  'Rücken': {MuscleId.lats, MuscleId.traps, MuscleId.lowerBack},
  'Schultern': {MuscleId.frontDelts, MuscleId.sideDelts, MuscleId.rearDelts},
  'Arme': {MuscleId.biceps, MuscleId.triceps, MuscleId.forearms},
  'Beine': {
    MuscleId.quads,
    MuscleId.hamstrings,
    MuscleId.glutes,
    MuscleId.calves,
    MuscleId.adductors,
  },
  'Bauch': {MuscleId.abs, MuscleId.obliques},
};
