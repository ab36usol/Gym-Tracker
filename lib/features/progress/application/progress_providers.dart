import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/calculations/strength_estimate.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'progress_providers.g.dart';

typedef ProgressSelectionState = ({
  int? exerciseId,
  ProgressRange range,
  ProgressMetric metric,
});

/// What the progress tab shows. Kept alive so the choice survives tab
/// switches; other pages can preselect an exercise.
@Riverpod(keepAlive: true)
class ProgressSelection extends _$ProgressSelection {
  @override
  ProgressSelectionState build() => (
    exerciseId: null,
    range: ProgressRange.threeMonths,
    metric: ProgressMetric.oneRepMax,
  );

  void selectExercise(int exerciseId) => state = (
    exerciseId: exerciseId,
    range: state.range,
    metric: state.metric,
  );

  void setRange(ProgressRange range) => state = (
    exerciseId: state.exerciseId,
    range: range,
    metric: state.metric,
  );

  void setMetric(ProgressMetric metric) => state = (
    exerciseId: state.exerciseId,
    range: state.range,
    metric: metric,
  );
}

/// Exercises with working sets, most recently trained first.
@riverpod
Stream<List<TrainedExercise>> trainedExercises(Ref ref) =>
    ref.watch(progressRepositoryProvider).watchTrainedExercises();

/// Weekly chart data (aggregated per session in SQL, per week in Dart).
@riverpod
Stream<List<WeeklyProgress>> weeklyProgress(
  Ref ref,
  int exerciseId,
  ProgressRange range,
) => ref
    .watch(progressRepositoryProvider)
    .watchWeeklyProgress(
      exerciseId,
      range,
      now: ref.watch(clockProvider).now(),
    );

/// Current personal 1RM estimate from the recent history of [exerciseId].
@riverpod
AsyncValue<OneRepMaxEstimate?> oneRepMaxEstimate(Ref ref, int exerciseId) {
  final now = ref.watch(clockProvider).now();
  return ref
      .watch(exerciseHistoryProvider(exerciseId))
      .whenData(
        (entries) => estimatePersonalOneRepMax([
          for (final e in entries)
            for (final s in e.sets)
              if (s.isWorkingSet)
                (date: e.session.date, reps: s.reps, weight: s.weight),
        ], now: now),
      );
}
