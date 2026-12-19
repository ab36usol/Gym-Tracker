import 'package:gym_tracker/domain/muscles/muscle.dart';

/// Side of a one-sided set (one arm / one leg). A normal set has no side.
/// Stored by [name] in `set_entries.side` – never rename.
enum TrainedSide {
  left('L', 'Nur links'),
  right('R', 'Nur rechts');

  const TrainedSide(this.short, this.label);

  final String short;
  final String label;

  static TrainedSide? tryParse(String? value) =>
      values.where((s) => s.name == value).firstOrNull;
}

/// Both sides → left → right → both sides (tap on the side button).
TrainedSide? nextSide(TrainedSide? side) => switch (side) {
  null => TrainedSide.left,
  TrainedSide.left => TrainedSide.right,
  TrainedSide.right => null,
};

/// Muscles that were trained on ONE side only.
///
/// [sidesByExercise]: sides of the working sets per exercise (null = both
/// sides). A muscle is missing here if both of its halves were trained.
Map<MuscleId, TrainedSide> oneSidedMuscles(
  Map<int, Map<MuscleId, MuscleRole>> musclesByExercise,
  Map<int, Set<TrainedSide?>> sidesByExercise,
) {
  final sides = <MuscleId, Set<TrainedSide?>>{};
  for (final MapEntry(key: id, value: muscles) in musclesByExercise.entries) {
    for (final muscle in muscles.keys) {
      (sides[muscle] ??= {}).addAll(sidesByExercise[id] ?? const {null});
    }
  }
  return {
    for (final MapEntry(key: muscle, value: set) in sides.entries)
      if (set.length == 1) muscle: ?set.single,
  };
}
