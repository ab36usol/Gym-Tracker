import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;
  late int bench;

  setUp(() async {
    env = await createTestEnv();
    bench = await seededExerciseId(env.db, 'bench_press');
    // Last time: 2 × 8 × 80 kg, all reps done.
    final past = WorkoutRepository(
      env.db,
      clock: () => DateTime(2026, 12, 14, 18),
    );
    final p = await past.startSession();
    await past.addSet(sessionId: p, exerciseId: bench, reps: 8, weight: 80);
    await past.addSet(sessionId: p, exerciseId: bench, reps: 8, weight: 80);
    await past.finishSession(p, endedAt: DateTime(2026, 12, 14, 19));
    // Today: running workout, prefilled with last time's values.
    final repo = WorkoutRepository(env.db, clock: env.clock.now);
    final s = await repo.startSession();
    await repo.addPrefilledSets(
      sessionId: s,
      exerciseId: bench,
      exercisePosition: 0,
      sets: const [
        SetValues(reps: 8, weight: 80.0),
        SetValues(reps: 8, weight: 80.0),
      ],
    );
  });
  tearDown(() => env.dispose());

  Finder byKeyPrefix(String prefix) => find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(prefix),
  );

  List<String> weights(WidgetTester tester) => tester
      .widgetList<TextField>(
        find.descendant(
          of: byKeyPrefix('weight_'),
          matching: find.byType(TextField),
        ),
      )
      .map((t) => t.controller!.text)
      .toList();

  Future<void> openWorkout(WidgetTester tester) async {
    await pumpTestApp(tester, env, size: const Size(400, 1200));
    await tester.tap(find.text('Training fortsetzen'));
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, String item) async {
    await tester.tap(find.byKey(Key('exerciseMenu_$bench')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  testWidgets('progression suggestion can be applied to the open sets', (
    tester,
  ) async {
    await openWorkout(tester);
    expect(find.textContaining('Vorschlag: 8 × 82,5 kg'), findsOneWidget);
    expect(find.textContaining('alle Wdh. geschafft'), findsOneWidget);

    await tester.tap(find.byKey(Key('applySuggestion_$bench')));
    await tester.pumpAndSettle();
    expect(weights(tester), ['82,5', '82,5']);
    expect(find.byKey(Key('applySuggestion_$bench')), findsNothing);
  });

  testWidgets('warm-up sets are added before the working sets', (tester) async {
    await openWorkout(tester);
    await openMenu(tester, 'Aufwärmsätze');
    expect(find.text('10 × 20 kg'), findsOneWidget);
    await tester.tap(find.byKey(const Key('addWarmups')));
    await tester.pumpAndSettle();
    // 80 kg: bar, 50 % = 40, 70 % = 55, 85 % = 67,5.
    expect(weights(tester), ['20', '40', '55', '67,5', '80', '80']);
    expect(find.text('A'), findsNWidgets(4));
  });

  testWidgets('plate calculator shows plates per side', (tester) async {
    await openWorkout(tester);
    await openMenu(tester, 'Scheibenrechner');
    expect(
      tester.widget<Text>(find.byKey(const Key('platesPerSide'))).data,
      'Je Seite: 25 + 5 kg',
    );
    await tester.tap(find.byKey(const Key('bar_15')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('platesPerSide'))).data,
      'Je Seite: 25 + 5 + 2,5 kg',
    );
    await tester.enterText(find.byKey(const Key('plateWeight')), '16');
    await tester.pumpAndSettle();
    expect(find.textContaining('Nicht genau möglich'), findsOneWidget);
  });

  testWidgets('RPE per set via long press', (tester) async {
    // Smileys on: the rating is shown as a face; off: as "@8,5".
    await openWorkout(tester);
    await tester.longPress(byKeyPrefix('warmup_').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rpe_8,5')));
    await tester.pumpAndSettle();
    expect(byKeyPrefix('effortIcon_'), findsOneWidget);

    await tester.longPress(byKeyPrefix('warmup_').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rpe_none')));
    await tester.pumpAndSettle();
    expect(byKeyPrefix('effortIcon_'), findsNothing);
  });

  testWidgets('note for the training', (tester) async {
    await openWorkout(tester);
    await tester.tap(find.byKey(const Key('workoutMenu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notiz hinzufügen'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('sessionNoteField')),
      'Schulter etwas gezwickt',
    );
    await tester.tap(find.byKey(const Key('saveSessionNote')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('sessionNote')),
        matching: find.text('Schulter etwas gezwickt'),
      ),
      findsOneWidget,
    );
  });
}
