import 'package:gym_tracker/domain/calendar/calendar_logic.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

/// Choices for "how long before a planned training" (minutes).
const List<int> kReminderLeadOptions = [0, 15, 30, 60, 120];

/// Choices for the reminder time of planned days without a time (hour).
const List<int> kReminderHourOptions = [7, 8, 9, 10, 12, 16, 18];

/// Reminders are scheduled this many days ahead (the app re-syncs on
/// every start and every change).
const int kReminderDaysAhead = 14;

/// Upper bound of pending system alarms.
const int kMaxReminders = 20;

/// A notification at [at] for the scheduled workout [id].
typedef TrainingReminder = ({int id, DateTime at, String title, String body});

String _clock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// "1 Stunde", "30 Minuten", …
String formatReminderLead(int minutes) => switch (minutes) {
  0 => 'Zur Startzeit',
  60 => '1 Stunde vorher',
  final m when m % 60 == 0 => '${m ~/ 60} Stunden vorher',
  final m => '$m Minuten vorher',
};

/// Name of a planned training as shown in the calendar.
String scheduledTitle(ScheduledWorkout w) =>
    switch ((w.planName, w.planDayName)) {
      (final p?, final d?) => '$p · $d',
      (_, final d?) => d,
      _ => 'Freies Training',
    };

/// Reminders for the planned trainings that are not done yet and lie in
/// the future (at most [kMaxReminders], earliest first).
///
/// With a time: [leadMinutes] before it. Without: at [hourWithoutTime]
/// on that day.
List<TrainingReminder> trainingReminders({
  required Iterable<ScheduledWorkout> scheduled,
  required Iterable<WorkoutSession> sessions,
  required DateTime now,
  required int leadMinutes,
  required int hourWithoutTime,
}) {
  final result = <TrainingReminder>[];
  for (final w in scheduled) {
    if (isScheduledDone(w, sessions)) continue;
    final time = w.timeOfDayMinutes;
    final day = w.date;
    final DateTime at;
    final String body;
    if (time != null) {
      final start = DateTime(
        day.year,
        day.month,
        day.day,
        time ~/ 60,
        time % 60,
      );
      at = start.subtract(Duration(minutes: leadMinutes));
      body = leadMinutes == 0
          ? 'Jetzt geht es los (${_clock(time)} Uhr).'
          : 'Geplant für ${_clock(time)} Uhr.';
    } else {
      at = DateTime(day.year, day.month, day.day, hourWithoutTime);
      body = 'Heute steht ein Training an.';
    }
    if (!at.isAfter(now)) continue;
    final note = w.note;
    result.add((
      id: w.id,
      at: at,
      title: 'Training: ${scheduledTitle(w)}',
      body: note == null || note.isEmpty ? body : '$body $note',
    ));
  }
  result.sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  });
  return result.take(kMaxReminders).toList();
}
