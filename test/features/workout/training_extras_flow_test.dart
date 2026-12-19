import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/app.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/data/repositories/achievement_repository.dart';
import 'package:gym_tracker/data/repositories/settings_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/achievements/achievements.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

/// Slow device: the page has long switched to "Kein laufendes Training"
/// when the badges are ready.
class _SlowAchievements extends AchievementRepository {
  _SlowAchievements(super.db);

  @override
  Future<AchievementInput> load(DateTime now) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return super.load(now);
  }
}

void main() {
  late TestEnv env;
  late int butterfly;
  late int reverse;

  setUp(() async {
    env = await createTestEnv();
    butterfly = await seededExerciseId(env.db, 'pec_deck');
    reverse = await seededExerciseId(env.db, 'reverse_pec_deck');
    final past = WorkoutRepository(
      env.db,
      clock: () => DateTime(2026, 12, 14, 18),
    );
    final p = await past.startSession();
    await past.addSet(sessionId: p, exerciseId: butterfly, reps: 8, weight: 40);
    await past.finishSession(p, endedAt: DateTime(2026, 12, 14, 19));
    final repo = WorkoutRepository(env.db, clock: env.clock.now);
    final s = await repo.startSession();
    await repo.addPrefilledSets(
      sessionId: s,
      exerciseId: butterfly,
      exercisePosition: 0,
      sets: const [SetValues(reps: 8, weight: 40)],
    );
  });
  tearDown(() => env.dispose());

  Finder byKeyPrefix(String prefix) => find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(prefix),
  );

  Future<void> openWorkout(WidgetTester tester) async {
    await pumpTestApp(tester, env, size: const Size(400, 1200));
    await tester.tap(find.text('Training fortsetzen'));
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('finishWorkout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmFinish')));
    await tester.pumpAndSettle();
  }

  testWidgets('slow device: finishing still shows the summary on "Heute"', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() => unmountApp(tester));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...env.overrides,
          achievementRepositoryProvider.overrideWithValue(
            _SlowAchievements(env.db),
          ),
        ],
        child: const GymTrackerApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Training fortsetzen'));
    await tester.pumpAndSettle();
    await tester.tap(byKeyPrefix('complete_'));
    await tester.pumpAndSettle();
    await finish(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workoutDoneDialog')), findsOneWidget);
    expect(find.text('Kein laufendes Training'), findsNothing);
  });

  testWidgets('smiley after ticking a set and advice at the end', (
    tester,
  ) async {
    await openWorkout(tester);
    expect(byKeyPrefix('effortRow_'), findsNothing); // only completed sets
    await tester.tap(byKeyPrefix('complete_'));
    await tester.pumpAndSettle();
    await tester.tap(byKeyPrefix('effort_easy_'));
    await tester.pumpAndSettle();
    expect(byKeyPrefix('effortIcon_'), findsOneWidget);

    await finish(tester);
    expect(find.byKey(const Key('trainingAdvice')), findsOneWidget);
    expect(
      find.text('War leicht: nächstes Mal 45 kg statt 40 kg.'),
      findsOneWidget,
    );
  });

  testWidgets('finishing without smileys shows no advice', (tester) async {
    await openWorkout(tester);
    await tester.tap(byKeyPrefix('complete_'));
    await tester.pumpAndSettle();
    await finish(tester);
    expect(find.byKey(const Key('workoutDoneDialog')), findsOneWidget);
    expect(find.byKey(const Key('trainingAdvice')), findsNothing);
  });

  testWidgets('second direction is added with one tap', (tester) async {
    await openWorkout(tester);
    expect(find.text('Gegenrichtung: Butterfly Reverse'), findsOneWidget);
    await tester.tap(find.byKey(Key('opposite_$butterfly')));
    await tester.pumpAndSettle();
    expect(find.text('Butterfly Reverse (Maschine)'), findsOneWidget);
    expect(find.byKey(Key('addSet_$reverse')), findsOneWidget);
    expect(byKeyPrefix('opposite_'), findsNothing); // both are there now
  });

  testWidgets('picker: filter chips, recent exercises, create a new one', (
    tester,
  ) async {
    await openWorkout(tester);
    await tester.tap(find.byKey(const Key('addExercise')));
    await tester.pumpAndSettle();
    // The only trained exercise is already part of the training.
    expect(find.text('Zuletzt benutzt'), findsNothing);

    await tester.tap(find.byKey(const Key('pickerGroup_Rücken')));
    await tester.pumpAndSettle();
    expect(find.text('Langhantelrudern'), findsOneWidget);
    expect(find.text('Bankdrücken'), findsNothing);
    await tester.tap(find.byKey(const Key('pickerGroup_Rücken')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('exercisePickerSearch')),
      'Zauberübung',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pickerEmpty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('pickerCreate')));
    await tester.pumpAndSettle();
    // Name is prefilled; choose a muscle and save.
    expect(find.widgetWithText(TextFormField, 'Zauberübung'), findsOneWidget);
    final list = find.byKey(const Key('muscleListPicker'));
    await tester.scrollUntilVisible(list, 200, scrollable: pageScrollable());
    await tester.drag(pageScrollable(), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(list);
    await tester.pumpAndSettle();
    final chest = find.descendant(
      of: find.byKey(const Key('role_chest')),
      matching: find.text('Primär'),
    );
    await tester.ensureVisible(chest);
    await tester.pumpAndSettle();
    await tester.tap(chest);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('saveExercise')));
    await tester.pumpAndSettle();

    // Back in the training, the new exercise is already part of it.
    expect(find.byKey(const Key('finishWorkout')), findsOneWidget);
    expect(find.text('Zauberübung'), findsOneWidget);
  });

  testWidgets('one-sided training is hidden by default', (tester) async {
    await openWorkout(tester);
    await tester.tap(find.byKey(Key('exerciseMenu_$butterfly')));
    await tester.pumpAndSettle();
    expect(find.text('Einseitig (L/R)'), findsNothing);
  });

  group('everything switched off', () {
    setUp(
      () => SettingsRepository(env.db)
          .update((p) => p.copyWith(setEffort: false, oppositeExercise: false)),
    );

    testWidgets('no extra buttons', (tester) async {
      await openWorkout(tester);
      await tester.tap(byKeyPrefix('complete_'));
      await tester.pumpAndSettle();
      expect(byKeyPrefix('effort'), findsNothing);
      expect(byKeyPrefix('opposite_'), findsNothing);
      expect(byKeyPrefix('side_'), findsNothing);
    });
  });

  group('one-sided switched on', () {
    setUp(
      () =>
          SettingsRepository(env.db)
              .update((UserPreferences p) => p.copyWith(oneSided: true)),
    );

    testWidgets('left only: label, new sets, half muscle map', (tester) async {
      await openWorkout(tester);
      await tester.tap(find.byKey(Key('exerciseMenu_$butterfly')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Einseitig (L/R)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sideOption_left')));
      await tester.pumpAndSettle();
      expect(find.text('L'), findsOneWidget);

      // New sets take the side over; a tap switches only this set.
      await tester.tap(find.byKey(Key('addSet_$butterfly')));
      await tester.pumpAndSettle();
      expect(find.text('L'), findsNWidgets(2));
      await tester.tap(byKeyPrefix('side_').last);
      await tester.pumpAndSettle();
      expect(find.text('R'), findsOneWidget);

      await tester.tap(byKeyPrefix('complete_').first);
      await tester.pumpAndSettle();
      await finish(tester);
      await tester.tap(find.byKey(const Key('workoutDoneClose')));
      await tester.pumpAndSettle();
      final map = tester.widget<MuscleMap>(
        find.byKey(const Key('todayMuscleMap')),
      );
      expect(map.oneSided[MuscleId.chest], TrainedSide.left);
      final halves = [
        for (final p in tester.widgetList<CustomPaint>(
          find.descendant(
            of: find.byKey(const Key('todayMuscleMap')),
            matching: find.byType(CustomPaint),
          ),
        ))
          if (p.painter case final MuscleMapPainter m) m.halves[MuscleId.chest],
      ];
      // Front view (mirrored): the person's left is on the right.
      expect(halves, [PictureHalf.right, PictureHalf.left]);
    });
  });
}
