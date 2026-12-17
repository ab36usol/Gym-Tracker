import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
    final plank = await seededExerciseId(env.db, 'plank');
    final running = await seededExerciseId(env.db, 'running');
    // Two days ago: plank 0:40, run 25 min / 5 km.
    final past = WorkoutRepository(
      env.db,
      clock: () => DateTime(2026, 12, 14, 18),
    );
    final s = await past.startSession();
    await past.addSet(
      sessionId: s,
      exerciseId: plank,
      reps: 0,
      weight: 0,
      durationSeconds: 40,
    );
    await past.addSet(
      sessionId: s,
      exerciseId: running,
      exercisePosition: 1,
      reps: 0,
      weight: 0,
      durationSeconds: 1500,
      distanceMeters: 5000,
    );
    await past.finishSession(s, endedAt: DateTime(2026, 12, 14, 19));
  });
  tearDown(() => env.dispose());

  Finder byKeyPrefix(String prefix) => find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(prefix),
  );

  Finder field(String prefix) => find.descendant(
    of: byKeyPrefix(prefix),
    matching: find.byType(TextField),
  );

  String text(WidgetTester tester, String prefix) =>
      tester.widget<TextField>(field(prefix)).controller!.text;

  Future<void> addExercise(
    WidgetTester tester,
    String search,
    String name,
  ) async {
    await tester.tap(find.byKey(const Key('addExercise')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exercisePickerSearch')),
      search,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, name));
    await tester.pumpAndSettle();
  }

  testWidgets('plank: stopwatch measures the hold, ticks the set and '
      'celebrates a longer hold', (tester) async {
    await pumpTestApp(tester, env);
    await tester.tap(find.byKey(const Key('startWorkout')));
    await tester.pumpAndSettle();
    await addExercise(tester, 'plank', 'Plank (Unterarmstütz)');

    // Prefilled with last time's duration, no weight/reps fields.
    expect(find.text('Letztes Mal: 0:40 min'), findsOneWidget);
    expect(text(tester, 'duration_'), '0:40');
    expect(field('weight_'), findsNothing);
    expect(field('distance_'), findsNothing);
    expect(find.text('Dauer (min:s)'), findsOneWidget);

    // Start the stopwatch, 45 s pass, stop.
    await tester.tap(byKeyPrefix('startStopwatch_'));
    await tester.pump();
    expect(byKeyPrefix('stopwatch_'), findsOneWidget);
    env.clock.current = env.clock.current.add(const Duration(seconds: 45));
    await tester.tap(find.byKey(const Key('stopStopwatch')));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Neuer Rekord! Plank (Unterarmstütz)'), findsOneWidget);
    expect(find.text('Längste Dauer: 0:45 min (+0:05 min)'), findsOneWidget);
    await tester.pumpAndSettle();

    expect(byKeyPrefix('stopwatch_'), findsNothing);
    expect(text(tester, 'duration_'), '0:45');
    expect(find.text('1/1'), findsOneWidget);
    // Ticking starts the rest timer like any set.
    expect(find.byKey(const Key('restTimerText')), findsOneWidget);
    await unmountApp(tester);
  });

  testWidgets('cardio: typed duration (minutes) and distance end up in the '
      'history', (tester) async {
    await pumpTestApp(tester, env);
    await tester.tap(find.byKey(const Key('startWorkout')));
    await tester.pumpAndSettle();
    await addExercise(tester, 'laufen', 'Laufen');

    expect(find.text('Letztes Mal: 25:00 min · 5 km'), findsOneWidget);
    expect(text(tester, 'duration_'), '25:00');
    expect(text(tester, 'distance_'), '5');

    // A plain number means minutes for cardio.
    await tester.enterText(field('duration_'), '30');
    await tester.enterText(field('distance_'), '5,5');
    await tester.pumpAndSettle();
    await tester.tap(byKeyPrefix('complete_'));
    await tester.pumpAndSettle();
    expect(text(tester, 'duration_'), '30:00');

    await tester.tap(find.byKey(const Key('finishWorkout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmFinish')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workoutDoneClose')));
    await tester.pumpAndSettle();

    await tapTab(tester, 'Übungen');
    await tester.enterText(find.byType(TextField), 'laufen');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laufen'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('trackingChip')), findsOneWidget);
    // Timed exercises have records instead of a 1RM estimate.
    expect(find.text('Stärke-Einschätzung'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('1.  30:00 min · 5,5 km'),
      200,
      scrollable: pageScrollable(),
    );
    expect(find.text('1.  30:00 min · 5,5 km'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Weiteste Distanz'),
      -200,
      scrollable: pageScrollable(),
    );
    expect(find.text('5,5 km'), findsOneWidget);
    await unmountApp(tester);
  });
}
