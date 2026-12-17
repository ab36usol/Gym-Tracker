import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/features/achievements/presentation/achievements_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;
  tearDown(() => env.dispose());

  Finder pageScroll() => find
      .descendant(
        of: find.byType(AchievementsPage),
        matching: find.byType(Scrollable),
      )
      .first;

  group('with 10 trainings', () {
    setUp(() async {
      env = await createTestEnv();
      final bench = await seededExerciseId(env.db, 'bench_press');
      // 10 trainings (Mon/Wed/Fri at 8:00) with bench 8 × 60 kg.
      for (var i = 0; i < 10; i++) {
        final start = DateTime(2026, 11, 2 + (i ~/ 3) * 7 + (i % 3) * 2, 8);
        final repo = WorkoutRepository(env.db, clock: () => start);
        final s = await repo.startSession(startedAt: start);
        await repo.addSet(sessionId: s, exerciseId: bench, reps: 8, weight: 60);
        await repo.finishSession(
          s,
          endedAt: start.add(const Duration(hours: 1)),
        );
      }
    });

    testWidgets('overview card, page and details', (tester) async {
      await pumpTestApp(tester, env, size: const Size(400, 1000));
      await tapTab(tester, 'Fortschritt');
      final card = find.byKey(const Key('achievementsCard'));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      // Erster Schritt, Eisenfresser Bronze, Frühaufsteher, Bankdrücker
      // Bronze (50 kg) and a 4-week streak.
      expect(
        find.descendant(of: card, matching: find.text('Eisenfresser')),
        findsOneWidget,
      );
      final totals = tester
          .widget<Text>(find.byKey(const Key('achievementsCardTotals')))
          .data!;
      expect(totals, startsWith('5 / '));

      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byType(AchievementsPage), findsOneWidget);
      expect(find.textContaining('5 von '), findsOneWidget);

      final bench = find.byKey(const Key('achievement_bench'));
      await tester.scrollUntilVisible(bench, 200, scrollable: pageScroll());
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: bench, matching: find.text('60 / 75 kg')),
        findsOneWidget,
      );
      await tester.tap(bench);
      await tester.pumpAndSettle();
      expect(find.text('Bronze · 50 kg'), findsOneWidget);
      expect(find.text('Erreicht am 02.11.2026'), findsOneWidget);
      expect(find.text('Silber · 75 kg'), findsOneWidget);
      expect(find.text('Noch nicht erreicht'), findsNWidgets(2));
      await tester.tapAt(const Offset(200, 20)); // close the sheet
      await tester.pumpAndSettle();

      // Secret badges stay hidden.
      final owl = find.byKey(const Key('achievement_night_owl'));
      await tester.scrollUntilVisible(owl, 200, scrollable: pageScroll());
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: owl, matching: find.text('???')),
        findsOneWidget,
      );
      await tester.tap(owl);
      await tester.pumpAndSettle();
      expect(find.text('Geheimes Abzeichen'), findsOneWidget);
      expect(find.textContaining('Nachteule'), findsNothing);
    });
  });

  group('first training', () {
    setUp(() async {
      env = await createTestEnv();
      final bench = await seededExerciseId(env.db, 'bench_press');
      final repo = WorkoutRepository(env.db, clock: env.clock.now);
      final s = await repo.startSession(
        startedAt: env.clock.now().subtract(const Duration(minutes: 40)),
      );
      await repo.addSet(sessionId: s, exerciseId: bench, reps: 8, weight: 50);
    });

    testWidgets('finishing shows the new badges', (tester) async {
      await pumpTestApp(tester, env);
      await tester.tap(find.text('Training fortsetzen'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('finishWorkout')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirmFinish')));
      // The badges are evaluated from the database (real async).
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();
        if (find.byKey(const Key('workoutDoneDialog')).evaluate().isNotEmpty) {
          break;
        }
      }
      final badges = find.byKey(const Key('newBadges'));
      expect(badges, findsOneWidget);
      expect(
        find.descendant(of: badges, matching: find.text('Erster Schritt')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: badges,
          matching: find.text('Bankdrücker · Bronze'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('workoutDoneClose')));
      await tester.pumpAndSettle();
    });
  });

  group('no trainings', () {
    setUp(() async => env = await createTestEnv());

    testWidgets('empty overview links to the badges', (tester) async {
      await pumpTestApp(tester, env);
      await tapTab(tester, 'Fortschritt');
      await tester.tap(find.byKey(const Key('emptyAchievements')));
      await tester.pumpAndSettle();
      expect(find.textContaining('0 von '), findsOneWidget);
    });
  });
}
