import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/calendar/calendar_logic.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

WorkoutSession _session(
  int id,
  DateTime start, {
  bool finished = true,
  int? planDayId,
}) => WorkoutSession(
  id: id,
  date: DateTime(start.year, start.month, start.day),
  startedAt: start,
  endedAt: finished ? start.add(const Duration(hours: 1)) : null,
  planDayId: planDayId,
);

ScheduledWorkout _planned(int id, DateTime date, {int? time, int? planDayId}) =>
    ScheduledWorkout(
      id: id,
      date: date,
      timeOfDayMinutes: time,
      planDayId: planDayId,
    );

void main() {
  group('calendarGridRange', () {
    test('starts on the Monday before the 1st and covers 6 weeks', () {
      // 1 Dec 2026 is a Tuesday.
      final r = calendarGridRange(DateTime(2026, 12, 16));
      expect(r.from, DateTime(2026, 11, 30));
      expect(r.to, DateTime(2027, 1, 11));
    });

    test('month starting on Monday; local midnight across DST', () {
      // 1 Mar 2027 is a Monday; DST starts on 28 Mar 2027.
      final r = calendarGridRange(DateTime(2027, 3, 31));
      expect(r.from, DateTime(2027, 3, 1));
      expect(r.to, DateTime(2027, 4, 12));
      expect(r.to.hour, 0);
    });

    test('contains the week of the focused day', () {
      final focused = DateTime(2026, 8, 31); // Monday, last week of August
      final r = calendarGridRange(focused);
      expect(r.from.isAfter(focused), isFalse);
      expect(r.to.isAfter(focused.add(const Duration(days: 6))), isTrue);
    });
  });

  group('groupEventsByDay', () {
    test('groups by day and sorts sessions and scheduled entries', () {
      final d = DateTime(2026, 12, 16);
      final events = groupEventsByDay(
        [
          SessionOverview(session: _session(2, DateTime(2026, 12, 16, 19))),
          SessionOverview(session: _session(1, DateTime(2026, 12, 16, 7))),
          SessionOverview(session: _session(3, DateTime(2026, 12, 17, 7))),
        ],
        [
          _planned(10, d),
          _planned(11, d, time: 18 * 60),
          _planned(12, d, time: 7 * 60),
        ],
      );
      expect(events.keys, unorderedEquals([d, DateTime(2026, 12, 17)]));
      expect(events[d]!.sessions.map((o) => o.session.id), [1, 2]);
      expect(events[d]!.scheduled.map((w) => w.id), [12, 11, 10]);
      expect(events[DateTime(2026, 12, 17)]!.scheduled, isEmpty);
    });
  });

  group('isScheduledDone', () {
    final day = DateTime(2026, 12, 16);

    test('free training: any finished session that day', () {
      final w = _planned(1, day);
      expect(
        isScheduledDone(w, [_session(1, DateTime(2026, 12, 16, 8))]),
        true,
      );
      expect(
        isScheduledDone(w, [
          _session(1, DateTime(2026, 12, 16, 8), finished: false),
        ]),
        isFalse,
      );
      expect(
        isScheduledDone(w, [_session(1, DateTime(2026, 12, 15, 8))]),
        false,
      );
    });

    test('plan day: needs a session of the same plan day', () {
      final w = _planned(1, day, planDayId: 7);
      expect(
        isScheduledDone(w, [_session(1, DateTime(2026, 12, 16, 8))]),
        isFalse,
      );
      expect(
        isScheduledDone(w, [
          _session(1, DateTime(2026, 12, 16, 8), planDayId: 7),
        ]),
        isTrue,
      );
    });
  });

  group('dayMarkers', () {
    final today = DateTime(2026, 12, 16);

    test('completed sessions, then open plans (planned / missed)', () {
      final events = DayEvents(
        sessions: [
          SessionOverview(session: _session(1, DateTime(2026, 12, 16, 8))),
          SessionOverview(
            session: _session(2, DateTime(2026, 12, 16, 9), finished: false),
          ),
        ],
        scheduled: [
          _planned(1, today), // done by session 1
          _planned(2, today, planDayId: 3),
        ],
      );
      expect(dayMarkers(events, today: today), [
        CalendarMarker.completed,
        CalendarMarker.planned,
      ]);
    });

    test('past plans without session are missed; limited to max', () {
      final past = DateTime(2026, 12, 10);
      final events = DayEvents(
        scheduled: [
          for (var i = 0; i < 5; i++) _planned(i, past, planDayId: i),
        ],
      );
      expect(
        dayMarkers(events, today: today),
        List.filled(3, CalendarMarker.missed),
      );
      expect(dayMarkers(events, today: today, max: 1), hasLength(1));
    });
  });

  test('timeOfDayToMinutes and scheduledStart', () {
    expect(timeOfDayToMinutes(18, 30), 1110);
    expect(
      scheduledStart(_planned(1, DateTime(2026, 12, 16), time: 1110)),
      DateTime(2026, 12, 16, 18, 30),
    );
    expect(scheduledStart(_planned(1, DateTime(2026, 12, 16))), isNull);
  });
}
