import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calendar/calendar_logic.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'calendar_providers.g.dart';

/// Scheduled workouts on days in [from, to).
@riverpod
Stream<List<ScheduledWorkout>> scheduledBetween(
  Ref ref,
  DateTime from,
  DateTime to,
) => ref.watch(scheduleRepositoryProvider).watchBetween(from, to);

/// Performed/running sessions on days in [from, to).
@riverpod
Stream<List<SessionOverview>> sessionOverviewsBetween(
  Ref ref,
  DateTime from,
  DateTime to,
) =>
    ref.watch(workoutRepositoryProvider).watchSessionOverviewsBetween(from, to);

/// Both of the above, grouped by day (key = local midnight).
@riverpod
AsyncValue<Map<DateTime, DayEvents>> calendarEvents(
  Ref ref,
  DateTime from,
  DateTime to,
) {
  final sessions = ref.watch(sessionOverviewsBetweenProvider(from, to));
  final scheduled = ref.watch(scheduledBetweenProvider(from, to));
  return switch ((sessions, scheduled)) {
    (AsyncData(value: final s), AsyncData(value: final p)) => AsyncData(
      groupEventsByDay(s, p),
    ),
    (AsyncError(:final error, :final stackTrace), _) ||
    (
      _,
      AsyncError(:final error, :final stackTrace),
    ) => AsyncError(error, stackTrace),
    _ => const AsyncLoading(),
  };
}
