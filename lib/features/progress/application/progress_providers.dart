import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/calculations/strength_estimate.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/stats/dashboard.dart';
import 'package:gym_tracker/domain/stats/dashboard_stats.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'progress_providers.g.dart';

/// The views of the progress tab.
enum ProgressView { overview, exercise, body }

typedef ProgressSelectionState = ({
  ProgressView view,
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
    view: ProgressView.overview,
    exerciseId: null,
    range: ProgressRange.threeMonths,
    metric: ProgressMetric.oneRepMax,
  );

  void setView(ProgressView view) => state = (
    view: view,
    exerciseId: state.exerciseId,
    range: state.range,
    metric: state.metric,
  );

  /// Selects [exerciseId] and switches to the per-exercise view.
  void selectExercise(int exerciseId) => state = (
    view: ProgressView.exercise,
    exerciseId: exerciseId,
    range: state.range,
    metric: state.metric,
  );

  void setRange(ProgressRange range) => state = (
    view: state.view,
    exerciseId: state.exerciseId,
    range: range,
    metric: state.metric,
  );

  void setMetric(ProgressMetric metric) => state = (
    view: state.view,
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

/// Period of the overview (kept alive like the exercise selection).
@Riverpod(keepAlive: true)
class DashboardRange extends _$DashboardRange {
  @override
  ProgressRange build() => ProgressRange.fourWeeks;

  void select(ProgressRange range) => state = range;
}

/// All sessions (one row each, aggregated in SQL) – input for streak and
/// weekly chart.
@riverpod
Stream<List<SessionOverview>> allSessionOverviews(Ref ref) => ref
    .watch(workoutRepositoryProvider)
    .watchSessionOverviewsBetween(DateTime(2000), DateTime(2100));

/// Exercise usage (sessions/sets per exercise) in [range].
@riverpod
Stream<List<ExerciseUsage>> exerciseUsage(Ref ref, ProgressRange range) => ref
    .watch(progressRepositoryProvider)
    .watchExerciseUsage(since: range.since(ref.watch(clockProvider).now()));

/// Everything the "Übersicht" view (and its share image) shows for the
/// selected [DashboardRange]. Not a family: while a new range loads, the
/// previous stats stay visible.
@riverpod
Future<DashboardStats> dashboardStats(Ref ref) async {
  final range = ref.watch(dashboardRangeProvider);
  final overviews = await ref.watch(allSessionOverviewsProvider.future);
  final usage = await ref.watch(exerciseUsageProvider(range).future);
  final exercises = await ref.watch(allExercisesProvider.future);
  return computeDashboardStats(
    overviews: overviews,
    range: range,
    now: ref.watch(clockProvider).now(),
    usage: usage,
    exerciseNames: {for (final e in exercises) e.id: e.name},
    exerciseMuscles: {for (final e in exercises) e.id: e.muscles},
  );
}
