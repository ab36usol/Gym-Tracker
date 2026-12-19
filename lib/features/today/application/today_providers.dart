import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/goals/weekly_goals.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/recovery/recovery.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:gym_tracker/domain/stats/dashboard.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'today_providers.g.dart';

/// Local midnight of the current day. Derived from the 1-second clock tick,
/// but only notifies listeners when the day actually changes.
@riverpod
DateTime today(Ref ref) {
  final now =
      ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now();
  return dateOnly(now);
}

/// Muscles of every distinct exercise with a working set today
/// (input for the heatmap).
@riverpod
Stream<Map<int, Map<MuscleId, MuscleRole>>> todayTrainedMuscles(Ref ref) => ref
    .watch(progressRepositoryProvider)
    .watchTrainedMusclesOn(ref.watch(todayProvider));

/// Sides trained today per exercise (one-sided sets).
@riverpod
Stream<Map<int, Set<TrainedSide?>>> todayTrainedSides(Ref ref) => ref
    .watch(progressRepositoryProvider)
    .watchTrainedSidesOn(ref.watch(todayProvider));

/// Today's sessions (finished and running).
@riverpod
Stream<List<SessionOverview>> todaySessions(Ref ref) {
  final day = ref.watch(todayProvider);
  return ref
      .watch(workoutRepositoryProvider)
      .watchSessionOverviewsBetween(day, nextDay(day));
}

/// Trainings planned for today.
@riverpod
Stream<List<ScheduledWorkout>> todayScheduled(Ref ref) =>
    ref.watch(scheduleRepositoryProvider).watchDay(ref.watch(todayProvider));

/// "Now" rounded down to 15 minutes – for slowly changing estimates
/// (recovery), so they don't rebuild every second.
@riverpod
DateTime quarterHour(Ref ref) {
  final now =
      ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now();
  return DateTime(
    now.year,
    now.month,
    now.day,
    now.hour,
    now.minute - now.minute % 15,
  );
}

/// Working sets of the last days (input for the recovery estimate).
@riverpod
Stream<List<ExerciseLoad>> recentExerciseLoads(Ref ref) {
  final today = ref.watch(todayProvider);
  // Whole days back, so the query only changes once a day.
  final since = DateTime(
    today.year,
    today.month,
    today.day - kRecoveryWindow.inDays,
  );
  return ref.watch(progressRepositoryProvider).watchExerciseLoadsSince(since);
}

Map<int, Map<MuscleId, MuscleRole>> _musclesByExercise(Ref ref) => {
  for (final e in ref.watch(allExercisesProvider).value ?? const <Exercise>[])
    e.id: e.muscles,
};

/// Estimated fatigue per muscle right now (most tired first).
@riverpod
List<MuscleRecovery> recovery(Ref ref) => muscleRecovery(
  ref.watch(recentExerciseLoadsProvider).value ?? const [],
  _musclesByExercise(ref),
  now: ref.watch(quarterHourProvider),
);

/// Trainings of the running week (Monday to Sunday).
@riverpod
Stream<List<SessionOverview>> weekSessions(Ref ref) {
  final week = startOfWeek(ref.watch(todayProvider));
  return ref
      .watch(workoutRepositoryProvider)
      .watchSessionOverviewsBetween(
        week,
        DateTime(week.year, week.month, week.day + 7),
      );
}

/// Working sets per exercise in the running week.
@riverpod
Stream<List<ExerciseUsage>> weekExerciseUsage(Ref ref) => ref
    .watch(progressRepositoryProvider)
    .watchExerciseUsage(since: startOfWeek(ref.watch(todayProvider)));

/// Progress towards the weekly goals of the settings.
@riverpod
WeeklyGoalProgress weeklyGoals(Ref ref) {
  final prefs = ref.watch(preferencesProvider).value ?? const UserPreferences();
  return weeklyGoalProgress(
    now: ref.watch(todayProvider),
    sessions: [
      for (final o
          in ref.watch(weekSessionsProvider).value ?? const <SessionOverview>[])
        (date: o.session.date, finished: o.session.isFinished),
    ],
    setsByExercise: {
      for (final u
          in ref.watch(weekExerciseUsageProvider).value ??
              const <ExerciseUsage>[])
        u.exerciseId: u.weightedSets,
    },
    musclesByExercise: _musclesByExercise(ref),
    trainingGoal: prefs.weeklyTrainingGoal,
    setGoal: prefs.weeklySetGoal,
  );
}

/// What the muscle map on "Heute" shows.
enum TodayMapMode { today, recovery }

/// The user's choice of [TodayMapMode]; null = automatic (recovery while
/// nothing was trained today).
@Riverpod(keepAlive: true)
class TodayMapSelection extends _$TodayMapSelection {
  @override
  TodayMapMode? build() => null;

  void select(TodayMapMode mode) => state = mode;
}
