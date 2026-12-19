import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

/// Moves the item at [oldIndex] so that it ends up at [newIndex] (the final
/// index, as reported by `ReorderableListView.onReorderItem`).
List<T> reorderList<T>(List<T> items, int oldIndex, int newIndex) {
  final result = [...items];
  final item = result.removeAt(oldIndex);
  result.insert(newIndex.clamp(0, result.length), item);
  return result;
}

/// Sets to create when a workout is started from a plan day.
///
/// Creates [PlanExercise.targetSets] sets. Per set:
/// - weight: plan target if set, otherwise last time's weight for that set
///   (or last time's final set), otherwise 0;
/// - reps: plan target if set, otherwise last time's reps, otherwise
///   [kDefaultReps];
/// - timed exercises: duration = plan target, otherwise last time's,
///   otherwise the default; distance = last time's.
List<SetValues> planPrefill(
  PlanExercise target,
  List<SetEntry> last, {
  ExerciseTracking tracking = ExerciseTracking.weightReps,
}) {
  final working = last.where((s) => !s.isWarmup).toList();
  SetEntry? lastFor(int i) =>
      i < working.length ? working[i] : (working.isEmpty ? null : working.last);

  if (tracking.isTimed) {
    return [
      for (var i = 0; i < target.targetSets; i++)
        SetValues(
          durationSeconds:
              target.targetDurationSeconds ??
              lastFor(i)?.durationSeconds ??
              defaultDurationSeconds(tracking),
          distanceMeters: tracking.hasDistance
              ? lastFor(i)?.distanceMeters
              : null,
          side: lastFor(i)?.side,
        ),
    ];
  }
  return [
    for (var i = 0; i < target.targetSets; i++)
      SetValues(
        reps: target.targetReps ?? lastFor(i)?.reps ?? kDefaultReps,
        weight: target.targetWeight ?? lastFor(i)?.weight ?? 0,
        side: lastFor(i)?.side,
      ),
  ];
}

/// Short target description, e.g. "3 × 10 · 60 kg · Pause 1:30",
/// timed: "3 × 0:45 min · Pause 1:00".
String describeTarget(
  PlanExercise t, {
  required String Function(double) formatWeight,
  ExerciseTracking tracking = ExerciseTracking.weightReps,
}) {
  final String sets;
  if (tracking.isTimed && t.targetDurationSeconds != null) {
    sets = '${t.targetSets} × ${formatSetDuration(t.targetDurationSeconds!)}';
  } else if (tracking.isTimed || t.targetReps == null) {
    sets = '${t.targetSets} ${t.targetSets == 1 ? 'Satz' : 'Sätze'}';
  } else {
    sets = '${t.targetSets} × ${t.targetReps}';
  }
  final weight = t.targetWeight == null || tracking.isTimed
      ? ''
      : ' · ${formatWeight(t.targetWeight!)}';
  final m = t.restSeconds ~/ 60;
  final s = (t.restSeconds % 60).toString().padLeft(2, '0');
  return '$sets$weight · Pause $m:$s';
}
