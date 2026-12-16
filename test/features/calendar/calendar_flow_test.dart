import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/plan_repository.dart';
import 'package:gym_tracker/data/repositories/schedule_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;
  late int bench;
  late int pastSession;
  late int todayPlan;

  // Test clock: Wed, 16 Dec 2026, 18:00.
  setUp(() async {
    env = await createTestEnv();
    bench = await seededExerciseId(env.db, 'bench_press');

    // Yesterday: free training 18:00–19:12.
    final past = WorkoutRepository(
      env.db,
      clock: () => DateTime(2026, 12, 15, 18),
    );
    pastSession = await past.startSession();
    await past.addSet(
      sessionId: pastSession,
      exerciseId: bench,
      reps: 5,
      weight: 40,
      isWarmup: true,
    );
    await past.addSet(
      sessionId: pastSession,
      exerciseId: bench,
      reps: 10,
      weight: 60,
    );
    await past.addSet(
      sessionId: pastSession,
      exerciseId: bench,
      reps: 8,
      weight: 62.5,
    );
    await past.finishSession(
      pastSession,
      endedAt: DateTime(2026, 12, 15, 19, 12),
    );

    // Plan day "Push" scheduled today at 18:30, and a missed entry on the 14th.
    final plans = PlanRepository(env.db);
    final plan = await plans.createPlan('PPL');
    final push = await plans.addDay(plan, 'Push');
    await plans.addExercise(push, bench, targetWeight: 65);
    final schedule = ScheduleRepository(env.db);
    todayPlan = await schedule.add(
      date: DateTime(2026, 12, 16),
      timeOfDayMinutes: 18 * 60 + 30,
      planDayId: push,
    );
    await schedule.add(date: DateTime(2026, 12, 14));
  });
  tearDown(() => env.dispose());

  Finder day(int d) => find.descendant(
    of: find.byWidgetPredicate((w) => w is TableCalendar),
    matching: find.text('$d'),
  );

  Future<void> openCalendar(WidgetTester tester) async {
    await pumpTestApp(tester, env);
    await tester.tap(find.text('Kalender'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows today\'s plan, markers and opens a past session with '
      'all sets', (tester) async {
    await openCalendar(tester);

    expect(find.text('Dezember 2026'), findsOneWidget);
    expect(find.text('Mi., 16.12.2026'), findsOneWidget);
    expect(find.text('PPL · Push'), findsOneWidget);
    expect(find.text('18:30 Uhr · geplant'), findsOneWidget);
    expect(find.byKey(Key('startScheduled_$todayPlan')), findsOneWidget);
    for (final d in [14, 15, 16]) {
      expect(
        find.byKey(Key('markers_${DateTime(2026, 12, d).toIso8601String()}')),
        findsOneWidget,
        reason: 'marker on day $d',
      );
    }

    // Missed entry on the 14th.
    await tester.tap(day(14).first);
    await tester.pumpAndSettle();
    expect(find.text('ohne Uhrzeit · verpasst'), findsOneWidget);

    // Yesterday's workout.
    await tester.tap(day(15).first);
    await tester.pumpAndSettle();
    expect(find.text('Di., 15.12.2026'), findsOneWidget);
    expect(find.text('Freies Training'), findsOneWidget);
    expect(find.textContaining('18:00–19:12 Uhr · 1:12:00'), findsOneWidget);
    expect(find.textContaining('1 Übung · 2 Sätze'), findsOneWidget);

    await tester.tap(find.byKey(Key('session_$pastSession')));
    await tester.pumpAndSettle();
    expect(find.text('Bankdrücken'), findsOneWidget);
    expect(find.text('5 × 40 kg'), findsOneWidget);
    expect(find.text('10 × 60 kg'), findsOneWidget);
    expect(find.text('8 × 62,5 kg'), findsOneWidget);
    expect(find.text('Volumen 1.100 kg'), findsOneWidget);
    expect(find.text('2 Sätze · 1.100 kg Volumen'), findsOneWidget);

    // Delete it -> back in the calendar, day is empty.
    await tester.tap(find.byKey(const Key('sessionMenu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Training löschen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmDeleteSession')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('addScheduled')), findsOneWidget);
    await tester.tap(day(15).first);
    await tester.pumpAndSettle();
    expect(find.text('Kein Training an diesem Tag.'), findsOneWidget);
  });

  testWidgets('enter a training for another day, edit and delete it', (
    tester,
  ) async {
    await openCalendar(tester);

    await tester.tap(day(18).first);
    await tester.pumpAndSettle();
    expect(find.text('Kein Training an diesem Tag.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('addScheduled')));
    await tester.pumpAndSettle();
    expect(find.text('Fr., 18.12.2026'), findsWidgets);
    expect(find.text('18:00 Uhr'), findsOneWidget);
    await tester.tap(find.byKey(const Key('schedulePlanDay')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PPL · Push').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('scheduleNote')), 'Brust');
    await tester.tap(find.byKey(const Key('saveSchedule')));
    await tester.pumpAndSettle();

    expect(find.text('PPL · Push'), findsOneWidget);
    expect(find.text('18:00 Uhr · geplant · Brust'), findsOneWidget);
    // Only today offers a start button.
    expect(
      find.byWidgetPredicate((w) => '${w.key}'.contains('startScheduled_')),
      findsNothing,
    );

    // Edit: remove the time.
    await tester.tap(find.text('PPL · Push'));
    await tester.pumpAndSettle();
    expect(find.text('Training bearbeiten'), findsOneWidget);
    await tester.tap(find.byKey(const Key('clearScheduleTime')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('saveSchedule')));
    await tester.pumpAndSettle();
    expect(find.text('ohne Uhrzeit · geplant · Brust'), findsOneWidget);

    // Week view keeps the selection.
    await tester.tap(find.text('Woche'));
    await tester.pumpAndSettle();
    expect(day(18), findsOneWidget);
    expect(day(1), findsNothing);

    // Delete via menu.
    await tester.tap(
      find.byWidgetPredicate((w) => '${w.key}'.contains('scheduledMenu_')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();
    expect(find.text('Kein Training an diesem Tag.'), findsOneWidget);
  });

  testWidgets('starting today\'s planned training opens the plan workout', (
    tester,
  ) async {
    await openCalendar(tester);
    await tester.tap(find.byKey(Key('startScheduled_$todayPlan')));
    await tester.pumpAndSettle();
    expect(find.text('Training – Push'), findsOneWidget);
    expect(find.text('Ziel: 3 × 10 · 65 kg · Pause 1:30'), findsOneWidget);
  });

  testWidgets('month navigation', (tester) async {
    await openCalendar(tester);
    await tester.tap(find.byKey(const Key('calendarNext')));
    await tester.pumpAndSettle();
    expect(find.text('Januar 2027'), findsOneWidget);
    await tester.tap(find.byKey(const Key('calendarPrev')));
    await tester.tap(find.byKey(const Key('calendarPrev')));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    await tester.tap(find.byKey(const Key('calendarToday')));
    await tester.pumpAndSettle();
    expect(find.text('Dezember 2026'), findsOneWidget);
    expect(find.text('Mi., 16.12.2026'), findsOneWidget);
  });

  testWidgets('wide window: calendar and day list side by side', (
    tester,
  ) async {
    await pumpTestApp(tester, env, size: const Size(1280, 800));
    await tester.tap(find.text('Kalender'));
    await tester.pumpAndSettle();
    final calendar = tester.getRect(find.byKey(const Key('calendarTitle')));
    final agenda = tester.getRect(find.byKey(const Key('agendaTitle')));
    expect(agenda.left, greaterThan(calendar.right));
    expect(find.text('PPL · Push'), findsOneWidget);
  });
}
