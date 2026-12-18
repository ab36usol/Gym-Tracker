import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/features/share/presentation/share_stats_page.dart';
import 'package:gym_tracker/features/share/presentation/share_training_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;
  late int bench;

  setUp(() async {
    env = await createTestEnv();
    bench = await seededExerciseId(env.db, 'bench_press');
    // Last week: 8 × 80 kg. This morning (finished): 8 × 82,5 kg = record.
    Future<void> session(DateTime start, double weight) async {
      final repo = WorkoutRepository(env.db, clock: () => start);
      final s = await repo.startSession();
      await repo.addSet(
        sessionId: s,
        exerciseId: bench,
        reps: 8,
        weight: weight,
      );
      await repo.finishSession(
        s,
        endedAt: start.add(const Duration(minutes: 50)),
      );
    }

    await session(DateTime(2026, 12, 9, 18), 80);
    await session(DateTime(2026, 12, 16, 7), 82.5);
  });
  tearDown(() => env.dispose());

  Future<void> waitForShare(WidgetTester tester) async {
    // Rendering the PNG needs real async time.
    for (var i = 0; i < 50 && env.imageSharer.shared.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  testWidgets('"Heute": share the finished training as an image', (
    tester,
  ) async {
    await pumpTestApp(tester, env, size: const Size(400, 1400));
    await tester.ensureVisible(find.byKey(const Key('shareToday')));
    await tester.tap(find.byKey(const Key('shareToday')));
    await tester.pumpAndSettle();

    expect(find.byType(ShareTrainingPage), findsOneWidget);
    expect(find.text('Training'), findsWidgets); // free training title
    expect(find.byKey(const Key('shareRecords')), findsOneWidget);
    expect(find.text('Bankdrücken: 82,5 kg · 1RM 104,5 kg'), findsOneWidget);
    expect(find.text('1 Satz · Top 8 × 82,5 kg'), findsOneWidget);

    await tester.tap(find.byKey(const Key('shareImage')));
    await waitForShare(tester);
    final png = env.imageSharer.shared['training_2026-12-16.png'];
    expect(png, isNotNull);
    // PNG signature, 1080 px wide (360 × 3).
    expect(png!.sublist(1, 4), 'PNG'.codeUnits);
    final width = png.buffer.asByteData().getUint32(16);
    expect(width, 1080);
    expect(env.imageSharer.lastText, contains('16.12.2026'));
  });

  testWidgets('calendar session detail offers sharing', (tester) async {
    await pumpTestApp(tester, env);
    await tapTab(tester, 'Kalender');
    await tester.tap(find.text('Freies Training').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shareSession')));
    await tester.pumpAndSettle();
    expect(find.byType(ShareTrainingPage), findsOneWidget);
  });

  testWidgets('progress overview: share the statistics as an image', (
    tester,
  ) async {
    await pumpTestApp(tester, env, size: const Size(400, 1400));
    await tapTab(tester, 'Fortschritt');
    await tester.tap(find.byKey(const Key('shareStats')));
    await tester.pumpAndSettle();

    expect(find.byType(ShareStatsPage), findsOneWidget);
    expect(find.text('Meine Trainingsstatistik'), findsOneWidget);
    expect(find.text('Letzte 4 Wochen · seit 18.11.2026'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('statsShareSessions')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('statsShareStreak')),
        matching: find.text('2 Wochen'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('statsShareBadges')), findsOneWidget);
    expect(find.text('Bankdrücken'), findsOneWidget); // top exercise

    // Changing the range here also changes the overview.
    await tester.tap(find.byKey(const Key('statsShareRange_all')));
    await tester.pumpAndSettle();
    expect(find.text('Seit 09.12.2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('shareImage')));
    await waitForShare(tester);
    final png = env.imageSharer.shared['statistik_2026-12-16.png'];
    expect(png, isNotNull);
    expect(png!.buffer.asByteData().getUint32(16), 1080);
    expect(env.imageSharer.lastText, 'Meine Trainingsstatistik 💪');

    await tester.tap(find.byTooltip('Zurück'));
    await tester.pumpAndSettle();
    final dashboardRange = tester.widget<SegmentedButton<Object>>(
      find.byKey(const Key('dashboardRange')),
    );
    expect(dashboardRange.selected.single.toString(), contains('all'));
  });

  testWidgets('the share button is only shown on the overview', (tester) async {
    await pumpTestApp(tester, env);
    await tapTab(tester, 'Fortschritt');
    expect(find.byKey(const Key('shareStats')), findsOneWidget);
    await tester.tap(find.byKey(const Key('progressView_exercise')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shareStats')), findsNothing);
  });

  group('finishing a workout', () {
    setUp(() async {
      final repo = WorkoutRepository(env.db, clock: env.clock.now);
      final s = await repo.startSession();
      await repo.addSet(sessionId: s, exerciseId: bench, reps: 5, weight: 90);
    });

    testWidgets('offers to share right away', (tester) async {
      await pumpTestApp(tester, env);
      await tester.tap(find.text('Training fortsetzen'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('finishWorkout')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirmFinish')));
      await tester.pumpAndSettle();

      expect(find.text('Training gespeichert 💪'), findsOneWidget);
      await tester.tap(find.byKey(const Key('workoutDoneShare')));
      await tester.pumpAndSettle();
      expect(find.byType(ShareTrainingPage), findsOneWidget);

      // Back goes to "Heute".
      await tester.tap(find.byTooltip('Zurück'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Heute'), findsOneWidget);
    });
  });
}
