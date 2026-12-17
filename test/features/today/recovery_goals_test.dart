import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/schedule_repository.dart';
import 'package:gym_tracker/data/repositories/settings_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/features/settings/presentation/settings_page.dart';
import 'package:gym_tracker/features/today/presentation/today_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

// Test clock: Wed, 16 Dec 2026, 18:00.
void main() {
  late TestEnv env;
  late int bench;
  setUp(() async {
    env = await createTestEnv();
    bench = await seededExerciseId(env.db, 'bench_press');
  });
  tearDown(() => env.dispose());

  Future<void> logSession(DateTime start, {int sets = 3}) async {
    final repo = WorkoutRepository(env.db, clock: () => start);
    final s = await repo.startSession();
    for (var i = 0; i < sets; i++) {
      await repo.addSet(sessionId: s, exerciseId: bench, reps: 8, weight: 60);
    }
    await repo.finishSession(
      s,
      endedAt: start.add(const Duration(hours: 1)),
      discardOpenSets: false,
    );
  }

  Finder inToday(Finder f) =>
      find.descendant(of: find.byType(TodayPage), matching: f);

  Future<void> showOnToday(WidgetTester tester, Finder f) async {
    await tester.scrollUntilVisible(
      f,
      200,
      scrollable: inToday(find.byType(Scrollable)).first,
    );
    await tester.pumpAndSettle();
  }

  group('weekly goal', () {
    testWidgets('shows trainings of the week and the week days', (
      tester,
    ) async {
      await pumpTestApp(tester, env);
      await showOnToday(tester, find.byKey(const Key('weeklyGoalCard')));
      expect(find.text('Wochenziel'), findsOneWidget);
      expect(find.byKey(const Key('weeklyTrainings')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('weeklyTrainings'))).data,
        '0 / 3',
      );
      expect(find.byKey(const Key('weekDay_7')), findsOneWidget);
    });

    group('with trainings', () {
      setUp(() async {
        await logSession(DateTime(2026, 12, 13, 10)); // last Sunday
        await logSession(DateTime(2026, 12, 14, 18)); // Monday
        await logSession(DateTime(2026, 12, 16, 7)); // today
      });

      testWidgets('counts this week only and shows the set goal', (
        tester,
      ) async {
        await SettingsRepository(env.db)
            .update((p) => p.copyWith(weeklySetGoal: 6));
        await pumpTestApp(tester, env);
        await showOnToday(tester, find.byKey(const Key('weeklySets_Bauch')));
        expect(
          tester.widget<Text>(find.byKey(const Key('weeklyTrainings'))).data,
          '2 / 3',
        );
        expect(find.text('Sätze pro Muskelgruppe (1 von 6)'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('weeklySets_Brust')),
            matching: find.text('6 / 6'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('reached goal is celebrated', (tester) async {
        await SettingsRepository(env.db)
            .update((p) => p.copyWith(weeklyTrainingGoal: 2));
        await pumpTestApp(tester, env);
        await showOnToday(tester, find.byKey(const Key('weeklyGoalCard')));
        expect(find.text('Wochenziel geschafft!'), findsOneWidget);
      });
    });

    testWidgets('no card without goals', (tester) async {
      await SettingsRepository(env.db)
          .update((p) => p.copyWith(weeklyTrainingGoal: 0));
      await pumpTestApp(tester, env);
      expect(find.byKey(const Key('weeklyGoalCard')), findsNothing);
    });
  });

  group('recovery', () {
    testWidgets('nothing trained recently: everything recovered', (
      tester,
    ) async {
      await pumpTestApp(tester, env);
      // Automatic mode shows today's training map.
      expect(find.byKey(const Key('todayMuscleMap')), findsOneWidget);
      await tester.tap(find.text('Erholung'));
      await tester.pumpAndSettle();
      await showOnToday(tester, find.byKey(const Key('recoveryAllFresh')));
      expect(find.byKey(const Key('recoveryMuscleMap')), findsOneWidget);
    });

    testWidgets('yesterday\'s bench press: chest still tired, '
        'shown automatically while nothing was trained today', (tester) async {
      await logSession(DateTime(2026, 12, 15, 18), sets: 6);
      await pumpTestApp(tester, env);
      expect(find.byKey(const Key('recoveryMuscleMap')), findsOneWidget);
      await showOnToday(tester, find.byKey(const Key('recovery_Bauch')));
      // 6 sets at 18:00 yesterday: ready after 54 h 15 min = Fri 00:15.
      expect(
        find.descendant(
          of: find.byKey(const Key('recovery_Brust')),
          matching: find.text('ermüdet · bereit Freitag 1 Uhr'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('recovery_Beine')),
          matching: find.text('erholt'),
        ),
        findsOneWidget,
      );

      await showOnToday(tester, find.text('Heute trainiert'));
      await tester.tap(find.text('Heute trainiert'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('todayMuscleMap')), findsOneWidget);
      expect(find.byKey(const Key('recoveryMuscleMap')), findsNothing);
    });
  });

  group('reminders', () {
    setUp(() async {
      final schedule = ScheduleRepository(env.db);
      // Tomorrow 19:00 and Friday without a time.
      await schedule.add(
        date: DateTime(2026, 12, 17),
        timeOfDayMinutes: 19 * 60,
      );
      await schedule.add(date: DateTime(2026, 12, 18));
      // Yesterday: in the past, no reminder.
      await schedule.add(date: DateTime(2026, 12, 15), timeOfDayMinutes: 600);
    });

    testWidgets('planned trainings are handed to the system', (tester) async {
      await pumpTestApp(tester, env);
      final last = env.reminders.last!;
      expect(last.map((r) => r.at), [
        DateTime(2026, 12, 17, 18),
        DateTime(2026, 12, 18, 9),
      ]);
      expect(last.first.title, 'Training: Freies Training');
      expect(env.reminders.permissionRequests, 1);
    });

    testWidgets('switching them off in the settings cancels them', (
      tester,
    ) async {
      await pumpTestApp(tester, env);
      expect(env.reminders.last, hasLength(2));
      await tester.tap(find.byKey(const Key('openSettings')));
      await tester.pumpAndSettle();
      final list = find
          .descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(Scrollable),
          )
          .first;

      final lead = find.byKey(const Key('reminderLead_15'));
      await tester.scrollUntilVisible(lead, 200, scrollable: list);
      await tester.ensureVisible(lead);
      await tester.pumpAndSettle();
      await tester.tap(lead);
      await tester.pumpAndSettle();
      expect(env.reminders.last!.first.at, DateTime(2026, 12, 17, 18, 45));

      final toggle = find.byKey(const Key('trainingReminders'));
      await tester.scrollUntilVisible(toggle, -200, scrollable: list);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(env.reminders.last, isEmpty);
      expect(find.byKey(const Key('reminderLead_15')), findsNothing);
    });
  });
}
