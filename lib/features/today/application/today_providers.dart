import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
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
