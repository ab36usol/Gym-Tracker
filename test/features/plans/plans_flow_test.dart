import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/plan_repository.dart';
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
  });
  tearDown(() => env.dispose());

  Finder byKeyPrefix(String prefix) => find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(prefix),
  );

  List<String> fieldTexts(WidgetTester tester, String prefix) => tester
      .widgetList<TextField>(
        find.descendant(
          of: byKeyPrefix(prefix),
          matching: find.byType(TextField),
        ),
      )
      .map((t) => t.controller!.text)
      .toList();

  Future<void> enterPrompt(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const Key('textPromptField')), text);
    await tester.pump();
    await tester.tap(find.byKey(const Key('textPromptConfirm')));
    await tester.pumpAndSettle();
  }

  testWidgets('create plan, day and exercise, edit targets, start workout '
      'with plan targets and plan rest time', (tester) async {
    await pumpTestApp(tester, env);

    await tester.tap(find.text('Pläne'));
    await tester.pumpAndSettle();
    expect(find.text('Noch keine Trainingspläne'), findsOneWidget);

    // Plan + day.
    await tester.tap(find.byKey(const Key('createPlan')));
    await tester.pumpAndSettle();
    await enterPrompt(tester, 'Push/Pull/Beine');
    expect(find.text('Push/Pull/Beine'), findsOneWidget);

    await tester.tap(find.byKey(const Key('addDay')));
    await tester.pumpAndSettle();
    await enterPrompt(tester, 'Push');
    expect(find.text('Noch keine Übungen'), findsOneWidget);

    // Open the day and add bench press.
    await tester.tap(find.text('Push'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('addPlanExercise')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exercisePickerSearch')),
      'bankdrücken',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Bankdrücken'));
    await tester.pumpAndSettle();
    expect(find.text('3 × 10 · Pause 1:30'), findsOneWidget);

    // Edit targets: 2 × 8 @ 70 kg, 2 min rest.
    await tester.tap(find.byKey(Key('planExercise_$bench')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('targetSets')), '2');
    await tester.enterText(find.byKey(const Key('targetReps')), '8');
    await tester.enterText(find.byKey(const Key('targetWeight')), '70');
    await tester.pump();
    await tester.tap(find.text('2:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('saveTargets')));
    await tester.pumpAndSettle();
    expect(find.text('2 × 8 · 70 kg · Pause 2:00'), findsOneWidget);

    // Start the workout from this day.
    await tester.tap(find.byKey(const Key('startThisDay')));
    await tester.pumpAndSettle();
    expect(find.text('Training – Push'), findsOneWidget);
    expect(find.text('Ziel: 2 × 8 · 70 kg · Pause 2:00'), findsOneWidget);
    expect(fieldTexts(tester, 'weight_'), ['70', '70']);
    expect(fieldTexts(tester, 'reps_'), ['8', '8']);
    expect(find.text('0/2'), findsOneWidget);

    await tester.tap(byKeyPrefix('complete_').first);
    await tester.pumpAndSettle();
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('Pause 2:00'), findsOneWidget);
  });

  group('with existing plan and a running workout', () {
    setUp(() async {
      final plans = PlanRepository(env.db);
      final plan = await plans.createPlan('Ganzkörper');
      final day = await plans.addDay(plan, 'Tag A');
      await plans.addExercise(day, bench);
      await WorkoutRepository(
        env.db,
        clock: () => DateTime(2026, 12, 16, 17, 30),
      ).startSession();
    });

    testWidgets('plan list shows the days; starting a day offers to resume '
        'the running workout instead', (tester) async {
      await pumpTestApp(tester, env);
      await tester.tap(find.text('Pläne'));
      await tester.pumpAndSettle();
      expect(find.text('Ganzkörper'), findsOneWidget);
      expect(find.textContaining('1 Tage · 1 Übungen'), findsOneWidget);

      await tester.tap(find.text('Ganzkörper'));
      await tester.pumpAndSettle();
      await tester.tap(byKeyPrefix('startDay_'));
      await tester.pumpAndSettle();
      expect(find.text('Training läuft bereits'), findsOneWidget);

      await tester.tap(find.text('Zum laufenden Training'));
      await tester.pumpAndSettle();
      // Free workout (no plan day) -> plain title.
      expect(find.text('Training'), findsOneWidget);
      expect(find.byKey(const Key('finishWorkout')), findsOneWidget);
    });
  });
}
