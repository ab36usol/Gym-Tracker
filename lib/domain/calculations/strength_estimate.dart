import 'package:gym_tracker/domain/calculations/strength.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';

/// Reps per set for muscle growth (hypertrophy) used for the "ideal training
/// weight" recommendation.
const int kHypertrophyReps = 12;

/// Rep counts shown in the training-weight table.
const List<int> kTrainingWeightReps = [5, 8, 10, 12, 15];

/// Sets within this many days count as "current" for the 1RM estimate.
const int kRecentEstimateDays = 8 * 7;

/// Above this rep count the Epley estimate is only rough.
const int kReliableRepLimit = 10;

/// Smallest weight step usually available (2 × 1,25 kg plates).
const double kWeightStep = 2.5;

/// A working set with the day it was performed.
typedef DatedSet = ({DateTime date, int reps, double weight});

/// How trustworthy a 1RM estimate is, based on the reps of its source set.
enum EstimateQuality {
  /// A real single (1 rep) – no estimate needed.
  exact,

  /// 2–[kReliableRepLimit] reps: Epley is reasonably accurate.
  good,

  /// More reps: only a rough estimate.
  rough;

  static EstimateQuality forReps(int reps) => reps <= 1
      ? exact
      : reps <= kReliableRepLimit
      ? good
      : rough;
}

/// Estimated personal one-rep max and the set it is based on.
class OneRepMaxEstimate {
  const OneRepMaxEstimate({
    required this.oneRepMax,
    required this.weight,
    required this.reps,
    required this.date,
    required this.isRecent,
  });

  final double oneRepMax;

  /// Source set.
  final double weight;
  final int reps;
  final DateTime date;

  /// Based on a set from the last [kRecentEstimateDays] days.
  final bool isRecent;

  EstimateQuality get quality => EstimateQuality.forReps(reps);
}

/// Estimates the current personal 1RM from working sets:
/// 1. only sets of the last [recentDays] days if there are any (strength
///    changes over time), otherwise all sets;
/// 2. among those prefer sets with at most [kReliableRepLimit] reps (Epley
///    gets inaccurate for high reps);
/// 3. take the set with the highest Epley 1RM (ties: the more recent one).
/// Returns null if there is no valid set.
OneRepMaxEstimate? estimatePersonalOneRepMax(
  Iterable<DatedSet> sets, {
  required DateTime now,
  int recentDays = kRecentEstimateDays,
}) {
  final valid = sets.where((s) => s.reps > 0 && s.weight > 0).toList();
  if (valid.isEmpty) return null;

  final today = dateOnly(now);
  final cutoff = DateTime(today.year, today.month, today.day - recentDays);
  final recent = valid.where((s) => !s.date.isBefore(cutoff)).toList();
  var pool = recent.isNotEmpty ? recent : valid;
  final reliable = pool.where((s) => s.reps <= kReliableRepLimit).toList();
  if (reliable.isNotEmpty) pool = reliable;

  DatedSet? best;
  var bestValue = 0.0;
  for (final s in pool) {
    final v = estimatedOneRepMax(s.weight, s.reps);
    if (best == null ||
        v > bestValue ||
        (v == bestValue && s.date.isAfter(best.date))) {
      best = s;
      bestValue = v;
    }
  }
  return OneRepMaxEstimate(
    oneRepMax: bestValue,
    weight: best!.weight,
    reps: best.reps,
    date: best.date,
    isRecent: recent.isNotEmpty,
  );
}

/// Inverse Epley: the weight that can be lifted for [reps] repetitions with
/// the given [oneRepMax]: `1RM / (1 + reps / 30)`; 1 rep → the 1RM itself.
double weightForReps(double oneRepMax, int reps) {
  if (oneRepMax <= 0 || reps <= 0) return 0;
  if (reps == 1) return oneRepMax;
  return oneRepMax / (1 + reps / 30);
}

/// Share of the 1RM that can be lifted for [reps] (e.g. 12 → ≈ 0.714).
double oneRepMaxShareForReps(int reps) => weightForReps(1, reps);

/// Rounds to the nearest available weight ([step] kg, default 2,5 kg).
double roundToStep(double kg, {double step = kWeightStep}) =>
    kg <= 0 ? 0 : (kg / step).round() * step;
