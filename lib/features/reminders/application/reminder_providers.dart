import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/reminders/training_reminders.dart';
import 'package:gym_tracker/features/today/application/today_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'reminder_providers.g.dart';

DateTime _reminderEnd(DateTime today) =>
    DateTime(today.year, today.month, today.day + kReminderDaysAhead + 1);

@riverpod
Stream<List<ScheduledWorkout>> _upcomingScheduled(Ref ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(scheduleRepositoryProvider)
      .watchBetween(today, _reminderEnd(today));
}

@riverpod
Stream<List<SessionOverview>> _upcomingSessions(Ref ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(workoutRepositoryProvider)
      .watchSessionOverviewsBetween(today, _reminderEnd(today));
}

/// Reminders that should be pending in the system right now; null while
/// the data is still loading. Empty when reminders are switched off.
@riverpod
List<TrainingReminder>? pendingReminders(Ref ref) {
  final prefs = ref.watch(preferencesProvider).value;
  final scheduled = ref.watch(_upcomingScheduledProvider).value;
  final sessions = ref.watch(_upcomingSessionsProvider).value;
  if (prefs == null || scheduled == null || sessions == null) return null;
  if (!prefs.trainingReminders) return const [];
  return trainingReminders(
    scheduled: scheduled,
    sessions: [for (final o in sessions) o.session],
    // Re-evaluated whenever the data or the day changes; reminders that
    // fall in the past meanwhile are ignored by the system side.
    now: ref.read(clockProvider).now(),
    leadMinutes: prefs.reminderLeadMinutes,
    hourWithoutTime: prefs.reminderHour,
  );
}
