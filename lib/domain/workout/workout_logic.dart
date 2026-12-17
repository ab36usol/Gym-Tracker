import 'package:gym_tracker/domain/calculations/strength.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

/// Default rest between sets (until plans define their own).
const int kDefaultRestSeconds = 90;

/// Reps used for a new set when there is no history at all.
const int kDefaultReps = 10;

/// All sets of one exercise within a session, in display order.
class SessionExerciseGroup {
  const SessionExerciseGroup({
    required this.exerciseId,
    required this.position,
    required this.sets,
  });

  final int exerciseId;

  /// Order of the exercise in the session.
  final int position;

  /// Sorted by set number.
  final List<SetEntry> sets;

  int get completedSets => sets.where((s) => s.isCompleted).length;
}

/// Groups sets by exercise, ordered by exercise position (then first set id).
List<SessionExerciseGroup> groupSetsByExercise(Iterable<SetEntry> sets) {
  final byExercise = <int, List<SetEntry>>{};
  for (final s in sets) {
    (byExercise[s.exerciseId] ??= []).add(s);
  }
  final groups = [
    for (final MapEntry(key: exerciseId, value: list) in byExercise.entries)
      SessionExerciseGroup(
        exerciseId: exerciseId,
        position: list.first.exercisePosition,
        sets: list..sort((a, b) => a.setNumber.compareTo(b.setNumber)),
      ),
  ];
  return groups..sort((a, b) {
    final byPos = a.position.compareTo(b.position);
    return byPos != 0 ? byPos : a.sets.first.id.compareTo(b.sets.first.id);
  });
}

/// Next free exercise position in a session.
int nextExercisePosition(Iterable<SessionExerciseGroup> groups) =>
    groups.isEmpty
    ? 0
    : groups.map((g) => g.position).reduce((a, b) => a > b ? a : b) + 1;

/// Values for one new set.
typedef SetValues = ({int reps, double weight});

/// Sets to create when an exercise is added: a copy of last time's working
/// sets, or one default set if the exercise was never trained.
List<SetValues> initialSetsFor(List<SetEntry> lastPerformance) {
  final working = lastPerformance.where((s) => !s.isWarmup).toList();
  final source = working.isNotEmpty ? working : lastPerformance;
  if (source.isEmpty) return const [(reps: kDefaultReps, weight: 0)];
  return [for (final s in source) (reps: s.reps, weight: s.weight)];
}

/// Values for the next set of an exercise already in the session:
/// the same as last time's set with that number if available, otherwise a
/// copy of the current last set.
SetValues nextSetValues(
  List<SetEntry> currentSets,
  List<SetEntry> lastPerformance,
) {
  final index = currentSets.length; // 0-based index of the new set
  if (index < lastPerformance.length) {
    final s = lastPerformance[index];
    return (reps: s.reps, weight: s.weight);
  }
  if (currentSets.isNotEmpty) {
    final s = currentSets.last;
    return (reps: s.reps, weight: s.weight);
  }
  return initialSetsFor(lastPerformance).first;
}

/// Totals shown while training and in the finish dialog.
class SessionTotals {
  const SessionTotals({
    required this.exercises,
    required this.completedSets,
    required this.openSets,
    required this.volume,
  });

  final int exercises;

  /// Completed working sets (no warm-ups).
  final int completedSets;

  /// Sets not ticked off yet (discarded when finishing).
  final int openSets;

  /// Σ reps × weight of completed working sets.
  final double volume;
}

SessionTotals sessionTotals(Iterable<SetEntry> sets) {
  final list = sets.toList();
  final working = list.where((s) => s.isWorkingSet).toList();
  return SessionTotals(
    exercises: list.map((s) => s.exerciseId).toSet().length,
    completedSets: working.length,
    openSets: list.where((s) => !s.isCompleted).length,
    volume: totalVolume([
      for (final s in working) (reps: s.reps, weight: s.weight),
    ]),
  );
}

/// Running rest timer, defined by its end time so it survives rebuilds and
/// the app being in the background.
class RestTimer {
  const RestTimer({required this.endsAt, required this.total});

  factory RestTimer.start(DateTime now, Duration duration) =>
      RestTimer(endsAt: now.add(duration), total: duration);

  final DateTime endsAt;
  final Duration total;

  Duration remaining(DateTime now) {
    final r = endsAt.difference(now);
    return r.isNegative ? Duration.zero : r;
  }

  bool isFinished(DateTime now) => !now.isBefore(endsAt);

  /// 1.0 at start → 0.0 when finished.
  double progress(DateTime now) => total.inMilliseconds <= 0
      ? 0
      : remaining(now).inMilliseconds / total.inMilliseconds;

  /// Adds (or with a negative value removes) time; never ends before [now].
  RestTimer adjust(Duration delta, DateTime now) {
    var end = endsAt.add(delta);
    if (end.isBefore(now)) end = now;
    final newTotal = total + delta;
    return RestTimer(
      endsAt: end,
      total: newTotal.isNegative ? Duration.zero : newTotal,
    );
  }
}

/// End time for a background rest notification: the end of a running
/// [timer], or null (no timer, already over, or notifications [enabled]
/// switched off).
DateTime? restNotificationTime(
  RestTimer? timer,
  DateTime now, {
  required bool enabled,
}) {
  if (!enabled || timer == null || timer.isFinished(now)) return null;
  return timer.endsAt;
}
