import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/training/effort.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

/// Smallest sensible weight increase per equipment (kg). 0 = bodyweight
/// (progress via reps).
double weightStepFor(Equipment equipment) => switch (equipment) {
  Equipment.barbell || Equipment.ezBar || Equipment.cable => 2.5,
  Equipment.dumbbell => 2,
  Equipment.machine => 5,
  Equipment.kettlebell => 4,
  Equipment.bodyweight => 0,
  Equipment.band || Equipment.other => 2.5,
};

double _roundDown(double kg, double step) =>
    step <= 0 ? kg : (kg / step + 1e-9).floorToDouble() * step;

// --- Progressive overload ----------------------------------------------------

enum ProgressionKind {
  /// All reps done last time: add weight.
  increaseWeight,

  /// Reps done, but it was hard enough: same weight again.
  keepWeight,

  /// Clearly missed the reps and the set was rated "hard": one step less.
  decreaseWeight,

  /// Not all reps done (or bodyweight): same weight, aim for more reps.
  moreReps,
}

/// Suggested values for the working sets of today.
class ProgressionSuggestion {
  const ProgressionSuggestion({
    required this.kind,
    required this.weight,
    required this.reps,
    required this.lastWeight,
    this.worstReps,
  });

  final ProgressionKind kind;
  final double weight;
  final int reps;

  /// Top weight of last time (for the explanation).
  final double lastWeight;

  /// Fewest reps of the top sets ([ProgressionKind.decreaseWeight] only).
  final int? worstReps;

  @override
  bool operator ==(Object other) =>
      other is ProgressionSuggestion &&
      other.kind == kind &&
      other.weight == weight &&
      other.reps == reps &&
      other.lastWeight == lastWeight &&
      other.worstReps == worstReps;

  @override
  int get hashCode => Object.hash(kind, weight, reps, lastWeight, worstReps);

  @override
  String toString() => 'ProgressionSuggestion($kind, $reps × $weight)';
}

/// A hard set that misses the goal by this many reps lowers the weight.
const int kMissedRepsForLessWeight = 2;

/// Double progression: if every working set at last time's top weight
/// reached the goal reps ([targetReps] from the plan, else the reps of the
/// first of those sets), add one [weightStepFor] step; otherwise keep the
/// weight and aim for the goal reps in all sets. Bodyweight: one rep more.
/// Null without completed working sets last time.
///
/// Rated sets (smileys / RPE, only with [useEffort]) refine this: weight is
/// only added if every rated top set was easy; if the reps were done but it
/// felt harder the weight stays; a hard set that missed the goal by
/// [kMissedRepsForLessWeight] or more reps lowers it by one step. Without a
/// plan target the goal of rated sets comes from [previousSets] (the
/// training before [lastSets]) if the weight is comparable.
ProgressionSuggestion? suggestProgression({
  required List<SetEntry> lastSets,
  required Equipment equipment,
  int? targetReps,
  bool useEffort = false,
  List<SetEntry> previousSets = const [],
}) {
  final working = [
    for (final s in lastSets)
      if (s.isWorkingSet && s.reps > 0) s,
  ];
  if (working.isEmpty) return null;
  final top = working.map((s) => s.weight).reduce((a, b) => a > b ? a : b);
  final topSets = [
    for (final s in working)
      if (s.weight == top) s,
  ];
  final step = weightStepFor(equipment);
  final efforts = [
    if (useEffort)
      for (final s in topSets) ?effortOfRpe(s.rpe),
  ];
  final rated = efforts.isNotEmpty;
  if (top <= 0 || step == 0) {
    final best = topSets.map((s) => s.reps).reduce((a, b) => a > b ? a : b);
    final hard = efforts.contains(SetEffort.hard);
    return ProgressionSuggestion(
      kind: hard ? ProgressionKind.keepWeight : ProgressionKind.moreReps,
      weight: top,
      reps: hard ? best : best + 1,
      lastWeight: top,
    );
  }
  final goal =
      targetReps ??
      (rated ? _previousGoal(previousSets, minWeight: top - step) : null) ??
      topSets.first.reps;
  final allDone = topSets.every((s) => s.reps >= goal);
  if (rated && allDone && efforts.any((e) => e != SetEffort.easy)) {
    return ProgressionSuggestion(
      kind: ProgressionKind.keepWeight,
      weight: top,
      reps: goal,
      lastWeight: top,
    );
  }
  final failed = topSets.any(
    (s) =>
        s.reps <= goal - kMissedRepsForLessWeight &&
        effortOfRpe(s.rpe) == SetEffort.hard,
  );
  if (rated && failed && top > step) {
    return ProgressionSuggestion(
      kind: ProgressionKind.decreaseWeight,
      weight: top - step,
      reps: goal,
      lastWeight: top,
      worstReps: topSets.map((s) => s.reps).reduce((a, b) => a < b ? a : b),
    );
  }
  return ProgressionSuggestion(
    kind: allDone ? ProgressionKind.increaseWeight : ProgressionKind.moreReps,
    weight: allDone ? top + step : top,
    reps: goal,
    lastWeight: top,
  );
}

/// Reps of the first top set in [sets] if its weight was at least
/// [minWeight] (a much lighter training is no fair goal).
int? _previousGoal(List<SetEntry> sets, {required double minWeight}) {
  SetEntry? best;
  for (final s in sets) {
    if (!s.isWorkingSet || s.reps <= 0) continue;
    if (best == null || s.weight > best.weight) best = s;
  }
  return best != null && best.weight >= minWeight ? best.reps : null;
}

/// Advice after a training for ONE exercise: only if at least one of its
/// working sets was rated (then the same rules as [suggestProgression]).
ProgressionSuggestion? adviceAfterTraining({
  required List<SetEntry> sets,
  required Equipment equipment,
  int? targetReps,
  List<SetEntry> previousSets = const [],
}) {
  if (!sets.any((s) => s.isWorkingSet && s.rpe != null)) return null;
  return suggestProgression(
    lastSets: sets,
    equipment: equipment,
    targetReps: targetReps,
    useEffort: true,
    previousSets: previousSets,
  );
}

/// The sets of [sets] that are comparable: only one-sided or only normal.
List<SetEntry> setsOfKind(List<SetEntry> sets, {required bool oneSided}) => [
  for (final s in sets)
    if ((s.side != null) == oneSided) s,
];

// --- Warm-up -----------------------------------------------------------------

/// Empty barbell (kg) per equipment, used by warm-up and plate calculator.
double defaultBarWeight(Equipment equipment) =>
    equipment == Equipment.ezBar ? 10 : 20;

/// Warm-up sets before [workingWeight], lightest first.
///
/// Barbell / SZ bar: empty bar × 10, then 50 % × 8, 70 % × 5, 85 % × 3
/// (rounded down to 2,5 kg). Other weighted equipment: 50 % × 10,
/// 75 % × 5 (rounded down to its weight step). Sets that would reach the
/// working weight or repeat a weight are left out; bodyweight: none.
List<({int reps, double weight})> warmupSets(
  double workingWeight,
  Equipment equipment,
) {
  final step = weightStepFor(equipment);
  if (workingWeight <= 0 || step == 0) return const [];
  final isBar = equipment == Equipment.barbell || equipment == Equipment.ezBar;
  final bar = defaultBarWeight(equipment);
  final plan = isBar
      ? [(1.0 * bar / workingWeight, 10), (0.5, 8), (0.7, 5), (0.85, 3)]
      : [(0.5, 10), (0.75, 5)];
  final result = <({int reps, double weight})>[];
  for (final (share, reps) in plan) {
    var weight = _roundDown(workingWeight * share, step);
    if (isBar && weight < bar) weight = bar;
    if (weight <= 0 || weight >= workingWeight) continue;
    if (result.any((s) => s.weight == weight)) continue;
    result.add((reps: reps, weight: weight));
  }
  return result;
}

// --- Plates ------------------------------------------------------------------

/// Usual plates in a gym (kg), heaviest first.
const List<double> kStandardPlates = [25, 20, 15, 10, 5, 2.5, 1.25];

/// Plates for one side of the bar.
class PlateBreakdown {
  const PlateBreakdown({
    required this.barWeight,
    required this.perSide,
    required this.remainder,
  });

  final double barWeight;

  /// Heaviest first.
  final List<double> perSide;

  /// Weight per side that cannot be loaded with the plates (0 = exact).
  final double remainder;

  bool get isExact => remainder < 0.001;

  /// Weight actually on the bar.
  double get loadedWeight =>
      barWeight + 2 * perSide.fold(0.0, (sum, p) => sum + p);
}

/// Plates per side for [totalWeight] on a bar of [barWeight] (greedy,
/// heaviest plates first). Null if the total is lighter than the bar.
PlateBreakdown? plateBreakdown(
  double totalWeight, {
  double barWeight = 20,
  List<double> plates = kStandardPlates,
}) {
  if (totalWeight + 0.001 < barWeight) return null;
  var side = (totalWeight - barWeight) / 2;
  final perSide = <double>[];
  for (final plate in plates) {
    while (side + 0.001 >= plate) {
      perSide.add(plate);
      side -= plate;
    }
  }
  return PlateBreakdown(
    barWeight: barWeight,
    perSide: perSide,
    remainder: side < 0.001 ? 0 : side,
  );
}

// --- RPE ---------------------------------------------------------------------

/// RPE values offered per set (rate of perceived exertion, 10 = maximum).
const List<double> kRpeOptions = [6, 7, 7.5, 8, 8.5, 9, 9.5, 10];
