/// Estimated one-rep max using the Epley formula: `w × (1 + reps / 30)`.
///
/// A single repetition IS the one-rep max, so `reps == 1` returns [weightKg]
/// unchanged (user decision). Returns 0 for non-positive [reps]/[weightKg].
///
/// NOTE: `ProgressRepository` evaluates the same rule in SQL; a repository
/// test keeps both in sync.
double estimatedOneRepMax(double weightKg, int reps) {
  if (reps <= 0 || weightKg <= 0) return 0;
  if (reps == 1) return weightKg;
  return weightKg * (1 + reps / 30);
}

/// Volume of a single set: reps × weight (kg).
double setVolume(int reps, double weightKg) {
  if (reps <= 0 || weightKg <= 0) return 0;
  return reps * weightKg;
}

/// Σ reps × weight over [sets].
double totalVolume(Iterable<({int reps, double weight})> sets) =>
    sets.fold(0, (sum, s) => sum + setVolume(s.reps, s.weight));
