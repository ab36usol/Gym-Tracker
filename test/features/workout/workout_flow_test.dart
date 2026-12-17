import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;
  late int bench;

  setUp(() async {
    env = await createTestEnv();
    bench = await seededExerciseId(env.db, 'bench_press');
    // Last bench session two days ago: 10 × 60 kg, 8 × 62,5 kg.
    final past = WorkoutRepository(
      env.db,
      clock: () => DateTime(2026, 12, 14, 18),
    );
    final s = await past.startSession();
    await past.addSet(sessionId: s, exerciseId: bench, reps: 10, weight: 60);
    await past.addSet(sessionId: s, exerciseId: bench, reps: 8, weight: 62.5);
    await past.finishSession(s, endedAt: DateTime(2026, 12, 14, 19));
  });
  tearDown(() => env.dispose());

  /// Widgets whose key starts with [prefix] (e.g. "weight_", "complete_").
  Finder byKeyPrefix(String prefix) => find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(prefix),
  );

  /// Texts of the weight/reps fields of all set rows, in display order.
  List<String> fieldTexts(WidgetTester tester, String prefix) => tester
      .widgetList<TextField>(
        find.descendant(
          of: byKeyPrefix(prefix),
          matching: find.byType(TextField),
        ),
      )
      .map((t) => t.controller!.text)
      .toList();

  testWidgets('full workout: add exercise (prefilled), tick set with rest '
      'timer, edit reps, finish -> appears in history', (tester) async {
    await pumpTestApp(tester, env);

    await tester.tap(find.byKey(const Key('startWorkout')));
    await tester.pumpAndSettle();
    expect(find.text('Füge deine erste Übung hinzu.'), findsOneWidget);
    expect(find.byKey(const Key('elapsedTime')), findsOneWidget);

    // Add bench press via the picker.
    await tester.tap(find.byKey(const Key('addExercise')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exercisePickerSearch')),
      'bankdrücken',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Bankdrücken'));
    await tester.pumpAndSettle();

    // Prefilled with last time's values.
    expect(find.text('Letztes Mal: 10 × 60 kg · 8 × 62,5 kg'), findsOneWidget);
    expect(fieldTexts(tester, 'weight_'), ['60', '62,5']);
    expect(fieldTexts(tester, 'reps_'), ['10', '8']);
    expect(find.text('0/2'), findsOneWidget);

    // Tick the first set -> rest timer.
    final completeButtons = byKeyPrefix('complete_');
    await tester.tap(completeButtons.first);
    await tester.pumpAndSettle();
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('Pause 1:30'), findsOneWidget);

    await tester.tap(find.text('+15'));
    await tester.pumpAndSettle();
    expect(find.text('Pause 1:45'), findsOneWidget);
    await tester.tap(find.byKey(const Key('restTimerClose')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('restTimerText')), findsNothing);

    // Edit reps of the second set (stored immediately), then add a third set.
    final repsFields = find.descendant(
      of: byKeyPrefix('reps_'),
      matching: find.byType(TextField),
    );
    await tester.enterText(repsFields.at(1), '9');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('addSet_$bench')));
    await tester.pumpAndSettle();
    expect(fieldTexts(tester, 'weight_'), ['60', '62,5', '62,5']);
    expect(fieldTexts(tester, 'reps_'), ['10', '9', '9']);

    // Finish: 1 completed set, 2 open sets are discarded.
    await tester.tap(find.byKey(const Key('finishWorkout')));
    await tester.pumpAndSettle();
    expect(find.text('Abgehakte Sätze: 1'), findsOneWidget);
    expect(find.text('Volumen: 600 kg'), findsOneWidget);
    expect(
      find.text('2 nicht abgehakte Sätze werden verworfen.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('confirmFinish')));
    await tester.pumpAndSettle();
    // "Training gespeichert" offers to share; close it.
    expect(find.byKey(const Key('workoutDoneDialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('workoutDoneClose')));
    await tester.pumpAndSettle();

    // Back on "Heute", no running workout any more.
    expect(find.widgetWithText(AppBar, 'Heute'), findsOneWidget);
    expect(find.text('Training starten'), findsOneWidget);

    // The exercise history now contains today's session.
    await tapTab(tester, 'Übungen');
    await tester.enterText(find.byType(TextField), 'bankdrücken');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bankdrücken'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Mi., 16.12.2026'),
      200,
      scrollable: pageScrollable(),
    );
    expect(find.text('Mi., 16.12.2026'), findsOneWidget);
    final todayCard = find.ancestor(
      of: find.text('Mi., 16.12.2026'),
      matching: find.byType(Card),
    );
    expect(
      find.descendant(of: todayCard, matching: find.text('1.  10 × 60 kg')),
      findsOneWidget,
    );
  });

  group('with a running workout (e.g. after an app crash)', () {
    setUp(() async {
      final repo = WorkoutRepository(
        env.db,
        clock: () => DateTime(2026, 12, 16, 17, 30),
      );
      final s = await repo.startSession();
      await repo.addSet(sessionId: s, exerciseId: bench, reps: 5, weight: 70);
    });

    testWidgets('"Heute" offers to resume it', (tester) async {
      await pumpTestApp(tester, env);
      expect(find.text('Training fortsetzen'), findsOneWidget);

      await tester.tap(find.byKey(const Key('startWorkout')));
      await tester.pumpAndSettle();
      expect(find.text('Bankdrücken'), findsOneWidget);
      expect(find.text('1/1'), findsOneWidget);
      expect(find.text('0:30:00'), findsOneWidget); // started 17:30, now 18:00
    });

    testWidgets('discarding deletes the workout', (tester) async {
      await pumpTestApp(tester, env);
      await tester.tap(find.byKey(const Key('startWorkout')));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Weitere Optionen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Training verwerfen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verwerfen'));
      await tester.pumpAndSettle();

      expect(find.text('Training starten'), findsOneWidget);
    });
  });

  testWidgets('beating a personal record is celebrated', (tester) async {
    await pumpTestApp(tester, env);
    await tester.tap(find.byKey(const Key('startWorkout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('addExercise')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exercisePickerSearch')),
      'bankdrücken',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Bankdrücken'));
    await tester.pumpAndSettle();

    // Same as last time: no record.
    await tester.tap(byKeyPrefix('complete_').first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('recordBanner')), findsNothing);
    await tester.pumpAndSettle();

    // 8 × 65 kg beats 62,5 kg (weight) and the 1RM.
    final weightFields = find.descendant(
      of: byKeyPrefix('weight_'),
      matching: find.byType(TextField),
    );
    await tester.enterText(weightFields.at(1), '65');
    await tester.pumpAndSettle();
    await tester.tap(byKeyPrefix('complete_').at(1));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Neuer Rekord! Bankdrücken'), findsOneWidget);
    expect(find.text('Höchstes Gewicht: 65 kg (+2,5 kg)'), findsOneWidget);
    expect(find.textContaining('Geschätztes 1RM: 82,3 kg'), findsOneWidget);

    // Disappears by itself.
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('recordBanner')), findsNothing);
    await unmountApp(tester);
  });
}
