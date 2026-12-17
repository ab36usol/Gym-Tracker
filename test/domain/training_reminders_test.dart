import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/reminders/training_reminders.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

void main() {
  final now = DateTime(2026, 12, 16, 18);

  ScheduledWorkout planned(
    int id,
    DateTime day, {
    int? time,
    int? planDayId,
    String? note,
  }) => ScheduledWorkout(
    id: id,
    date: day,
    timeOfDayMinutes: time,
    planDayId: planDayId,
    planName: planDayId == null ? null : 'PPL',
    planDayName: planDayId == null ? null : 'Push',
    note: note,
  );

  List<TrainingReminder> remind(
    List<ScheduledWorkout> scheduled, {
    List<WorkoutSession> sessions = const [],
    int lead = 60,
  }) => trainingReminders(
    scheduled: scheduled,
    sessions: sessions,
    now: now,
    leadMinutes: lead,
    hourWithoutTime: 9,
  );

  test('with a time: lead minutes before; without: at the chosen hour', () {
    final list = remind([
      planned(1, DateTime(2026, 12, 17), time: 18 * 60 + 30, planDayId: 5),
      planned(2, DateTime(2026, 12, 18), note: 'Beine!'),
    ]);
    expect(list, hasLength(2));
    expect(list[0].id, 1);
    expect(list[0].at, DateTime(2026, 12, 17, 17, 30));
    expect(list[0].title, 'Training: PPL · Push');
    expect(list[0].body, 'Geplant für 18:30 Uhr.');
    expect(list[1].at, DateTime(2026, 12, 18, 9));
    expect(list[1].title, 'Training: Freies Training');
    expect(list[1].body, 'Heute steht ein Training an. Beine!');
  });

  test('lead 0 = at the start time', () {
    final list = remind([
      planned(1, DateTime(2026, 12, 17), time: 7 * 60),
    ], lead: 0);
    expect(list.single.at, DateTime(2026, 12, 17, 7));
    expect(list.single.body, 'Jetzt geht es los (07:00 Uhr).');
  });

  test('past reminders and done trainings are skipped', () {
    final list = remind(
      [
        // Today 18:30 – reminder at 17:30 already passed.
        planned(1, DateTime(2026, 12, 16), time: 18 * 60 + 30),
        // Today without time – 9:00 passed.
        planned(2, DateTime(2026, 12, 16)),
        // Tomorrow, but already trained (same plan day).
        planned(3, DateTime(2026, 12, 17), time: 20 * 60, planDayId: 5),
        // Tomorrow, other plan day trained → still reminded.
        planned(4, DateTime(2026, 12, 17), time: 21 * 60, planDayId: 6),
      ],
      sessions: [
        WorkoutSession(
          id: 1,
          date: DateTime(2026, 12, 17),
          startedAt: DateTime(2026, 12, 17, 6),
          endedAt: DateTime(2026, 12, 17, 7),
          planDayId: 5,
        ),
      ],
    );
    expect(list.map((r) => r.id), [4]);
  });

  test('sorted by time and capped', () {
    final list = remind([
      for (var i = 0; i < kMaxReminders + 5; i++)
        planned(100 - i, DateTime(2026, 12, 17 + i), time: 10 * 60),
    ]);
    expect(list, hasLength(kMaxReminders));
    expect(list.first.id, 100);
    expect(list.first.at.isBefore(list.last.at), isTrue);
  });

  test('lead labels', () {
    expect(formatReminderLead(0), 'Zur Startzeit');
    expect(formatReminderLead(15), '15 Minuten vorher');
    expect(formatReminderLead(60), '1 Stunde vorher');
    expect(formatReminderLead(120), '2 Stunden vorher');
  });
}
