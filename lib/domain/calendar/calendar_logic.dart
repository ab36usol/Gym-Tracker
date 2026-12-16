import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

/// Number of days a month grid shows (6 weeks).
const int kCalendarGridDays = 42;

/// Date range [from, to) covering the whole month grid around [focusedDay]
/// (weeks start on Monday). The week containing [focusedDay] is always part
/// of it, so the same range also serves the week view.
({DateTime from, DateTime to}) calendarGridRange(DateTime focusedDay) {
  final from = startOfWeek(DateTime(focusedDay.year, focusedDay.month));
  return (
    from: from,
    to: DateTime(from.year, from.month, from.day + kCalendarGridDays),
  );
}

/// Everything that happens on one calendar day.
class DayEvents {
  const DayEvents({this.sessions = const [], this.scheduled = const []});

  /// Sorted by start time.
  final List<SessionOverview> sessions;

  /// Sorted by time of day (entries without time last).
  final List<ScheduledWorkout> scheduled;

  bool get isEmpty => sessions.isEmpty && scheduled.isEmpty;
}

/// Groups sessions and scheduled workouts by local day (key = midnight).
Map<DateTime, DayEvents> groupEventsByDay(
  Iterable<SessionOverview> sessions,
  Iterable<ScheduledWorkout> scheduled,
) {
  final s = <DateTime, List<SessionOverview>>{};
  final p = <DateTime, List<ScheduledWorkout>>{};
  for (final o in sessions) {
    (s[dateOnly(o.session.date)] ??= []).add(o);
  }
  for (final w in scheduled) {
    (p[dateOnly(w.date)] ??= []).add(w);
  }
  return {
    for (final day in {...s.keys, ...p.keys})
      day: DayEvents(
        sessions: [...?s[day]]
          ..sort((a, b) => a.session.startedAt.compareTo(b.session.startedAt)),
        scheduled: [...?p[day]]..sort(compareScheduled),
      ),
  };
}

/// Orders by time of day; entries without a time come last, ties by id.
int compareScheduled(ScheduledWorkout a, ScheduledWorkout b) {
  final ta = a.timeOfDayMinutes;
  final tb = b.timeOfDayMinutes;
  if (ta != tb) {
    if (ta == null) return 1;
    if (tb == null) return -1;
    return ta.compareTo(tb);
  }
  return a.id.compareTo(b.id);
}

/// A scheduled workout counts as done when a finished session exists on its
/// day – for the same plan day if one is linked, otherwise any session.
bool isScheduledDone(
  ScheduledWorkout scheduled,
  Iterable<WorkoutSession> sessionsOfDay,
) => sessionsOfDay.any(
  (s) =>
      s.isFinished &&
      isSameDay(s.date, scheduled.date) &&
      (scheduled.planDayId == null || s.planDayId == scheduled.planDayId),
);

/// Kind of dot shown below a calendar day.
enum CalendarMarker {
  /// A performed (finished) workout.
  completed,

  /// Planned for today or later, not done yet.
  planned,

  /// Planned in the past but never done.
  missed,
}

/// Markers for one day (at most [max]): completed workouts first, then
/// planned/missed entries that have no matching session.
List<CalendarMarker> dayMarkers(
  DayEvents events, {
  required DateTime today,
  int max = 3,
}) {
  final sessions = [for (final o in events.sessions) o.session];
  final isPast = dateOnly(events.scheduled.firstOrNull?.date ?? today)
      .isBefore(dateOnly(today));
  final markers = [
    for (final s in sessions)
      if (s.isFinished) CalendarMarker.completed,
    for (final w in events.scheduled)
      if (!isScheduledDone(w, sessions))
        isPast ? CalendarMarker.missed : CalendarMarker.planned,
  ];
  return markers.length > max ? markers.sublist(0, max) : markers;
}

/// Minutes since midnight from hour and minute.
int timeOfDayToMinutes(int hour, int minute) => hour * 60 + minute;

/// Start time of a scheduled workout as DateTime (null if it has no time).
DateTime? scheduledStart(ScheduledWorkout w) {
  final m = w.timeOfDayMinutes;
  return m == null
      ? null
      : DateTime(w.date.year, w.date.month, w.date.day, m ~/ 60, m % 60);
}
