import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/exercise_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_colors.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/test_database.dart';
import '../../helpers/muscle_map_helpers.dart';
import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await createTestEnv());
  tearDown(() => env.dispose());

  Future<void> openLibrary(WidgetTester tester, {Size? size}) async {
    await pumpTestApp(tester, env, size: size ?? const Size(400, 850));
    await tapTab(tester, 'Übungen');
  }

  testWidgets('lists seeded exercises and filters by search', (tester) async {
    await openLibrary(tester);
    expect(find.text('Ab Roller'), findsOneWidget); // alphabetically first

    await tester.enterText(find.byType(TextField), 'kniebeuge');
    await tester.pumpAndSettle();

    expect(find.text('Kniebeuge'), findsOneWidget);
    expect(find.text('Frontkniebeuge'), findsOneWidget);
    expect(find.text('Bankdrücken'), findsNothing);
    await unmountApp(tester);
  });

  testWidgets('muscle filter narrows the list', (tester) async {
    await openLibrary(tester);

    await tester.tap(find.widgetWithText(FilterChip, 'Muskel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bizeps').last);
    await tester.pumpAndSettle();

    expect(find.text('Hammercurls'), findsOneWidget);
    expect(find.text('Ab Roller'), findsNothing);
    expect(find.text('Zurücksetzen'), findsOneWidget);
    await unmountApp(tester);
  });

  group('with a logged bench press session', () {
    // DB writes happen in setUp (real async), not inside testWidgets.
    setUp(() async {
      final bench = await seededExerciseId(env.db, 'bench_press');
      final workouts = WorkoutRepository(
        env.db,
        clock: () => DateTime(2026, 12, 14, 18),
      );
      final s = await workouts.startSession();
      await workouts.addSet(
        sessionId: s,
        exerciseId: bench,
        reps: 10,
        weight: 60,
      );
      await workouts.addSet(
        sessionId: s,
        exerciseId: bench,
        reps: 8,
        weight: 62.5,
      );
    });

    testWidgets('detail page shows muscles, records and history', (
      tester,
    ) async {
      await openLibrary(tester);
      await tester.enterText(find.byType(TextField), 'bankdrücken');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bankdrücken'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppBar, 'Bankdrücken'), findsOneWidget);
      expect(find.text('Primär: Brust'), findsOneWidget);
      expect(find.text('Sekundär: Vordere Schulter, Trizeps'), findsOneWidget);
      expect(find.text('Langhantel'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Verlauf'), 200);
      expect(
        find.descendant(
          of: find.byKey(const Key('personalRecords')),
          matching: find.text('62,5 kg'),
        ),
        findsOneWidget,
      ); // max weight record
      expect(find.text('Mo., 14.12.2026'), findsOneWidget);
      expect(find.text('1.  10 × 60 kg'), findsOneWidget);
      expect(find.text('2.  8 × 62,5 kg'), findsOneWidget);
      await unmountApp(tester);
    });
  });

  testWidgets('create a custom exercise via the muscle list', (tester) async {
    await openLibrary(tester);
    await tester.tap(find.text('Übung anlegen'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Neue Übung'), findsOneWidget);

    // Saving without name and muscles shows both errors.
    await tester.tap(find.byKey(const Key('saveExercise')));
    await tester.pumpAndSettle();
    expect(find.text('Bitte einen Namen eingeben'), findsOneWidget);
    expect(
      find.text('Bitte mindestens einen primären Muskel wählen'),
      findsWidgets,
    );
    // Let the snackbar disappear again.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('exerciseName')),
      'Mein Latzug eng',
    );
    await tester.tap(find.text('Kabelzug'));
    await tester.pump();

    final listPicker = find.byKey(const Key('muscleListPicker'));
    await tester.scrollUntilVisible(
      listPicker,
      200,
      scrollable: pageScrollable(),
    );
    // Scroll it away from the bottom edge (save bar).
    await tester.drag(pageScrollable(), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(listPicker);
    await tester.pumpAndSettle();

    Future<void> pick(MuscleId muscle, String role) async {
      final row = find.byKey(Key('role_${muscle.name}'));
      await tester.scrollUntilVisible(row, 100, scrollable: pageScrollable());
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: row, matching: find.text(role)));
      await tester.pump();
    }

    await pick(MuscleId.lats, 'Primär');
    await pick(MuscleId.biceps, 'Sek.');

    await tester.tap(find.byKey(const Key('saveExercise')));
    await tester.pumpAndSettle();

    // Detail page of the new exercise.
    expect(find.widgetWithText(AppBar, 'Mein Latzug eng'), findsOneWidget);
    expect(find.text('Eigene Übung'), findsOneWidget);

    expect(find.text('Primär: Latissimus'), findsOneWidget);
    expect(find.text('Sekundär: Bizeps'), findsOneWidget);
    expect(find.text('Kabelzug'), findsOneWidget);

    // ... and it shows up in the library.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'latzug eng');
    await tester.pumpAndSettle();
    expect(find.text('Mein Latzug eng'), findsOneWidget);
    await unmountApp(tester);
  });

  testWidgets('tapping the muscle map cycles primary/secondary/off', (
    tester,
  ) async {
    await openLibrary(tester, size: const Size(1280, 900));
    await tester.tap(find.text('Übung anlegen'));
    await tester.pumpAndSettle();

    final front = env.geometry.front;
    Color chestColor() => musclePainter(tester, front).fills[MuscleId.chest]!;
    Future<void> tapChest() async {
      await tester.tapAt(muscleScreenPoint(tester, front, MuscleId.chest));
      await tester.pump();
    }

    expect(chestColor(), kMuscleColorNone);
    await tapChest();
    expect(chestColor(), kMuscleColorStrong); // primary
    await tapChest();
    expect(chestColor(), kMuscleColorLight); // secondary
    await tapChest();
    expect(chestColor(), kMuscleColorNone); // off
    await unmountApp(tester);
  });

  /// Scrolls the detail page until [finder] is fully visible.
  Future<void> showOnDetail(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 200);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openExercise(
    WidgetTester tester,
    String query,
    String name,
  ) async {
    await openLibrary(tester);
    await tester.enterText(find.byType(TextField), query);
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  testWidgets('built-in exercise shows its guide and a YouTube search', (
    tester,
  ) async {
    await openExercise(tester, 'kniebeuge', 'Kniebeuge');

    final guide = find.byKey(const Key('exerciseGuide'));
    await showOnDetail(tester, find.byKey(const Key('youtubeSearch')));
    expect(guide, findsOneWidget);
    final squat = env.guides['squat']!;
    expect(find.text(squat.steps.first), findsOneWidget);
    expect(find.text(squat.mistakes.first), findsOneWidget);
    expect(find.byKey(const Key('guideTips')), findsOneWidget);
    expect(find.byKey(const Key('openOwnVideo')), findsNothing);

    await tester.tap(find.byKey(const Key('youtubeSearch')));
    await tester.pumpAndSettle();
    expect(
      env.urlOpener.opened.single.queryParameters['search_query'],
      'Kniebeuge richtige Ausführung',
    );
    await unmountApp(tester);
  });

  group('with a custom exercise with video link', () {
    setUp(() async {
      await ExerciseRepository(env.db).createCustom(
        name: 'Meine Spezialübung',
        equipment: Equipment.cable,
        muscles: const {MuscleId.lats: MuscleRole.primary},
        videoUrl: 'youtu.be/abc',
      );
    });

    testWidgets('opens the own video link', (tester) async {
      await openExercise(tester, 'spezial', 'Meine Spezialübung');
      final ownVideo = find.byKey(const Key('openOwnVideo'));
      await showOnDetail(tester, ownVideo);
      await tester.tap(ownVideo);
      await tester.pumpAndSettle();
      expect(env.urlOpener.opened.single, Uri.parse('https://youtu.be/abc'));
      await unmountApp(tester);
    });

    testWidgets('shows a message if the link cannot be opened', (tester) async {
      env.urlOpener.succeed = false;
      await openExercise(tester, 'spezial', 'Meine Spezialübung');
      final search = find.byKey(const Key('youtubeSearch'));
      await showOnDetail(tester, search);
      await tester.tap(search);
      await tester.pumpAndSettle();
      expect(find.text('Link konnte nicht geöffnet werden'), findsOneWidget);
      await unmountApp(tester);
    });

    testWidgets('edit page validates and saves the video link', (tester) async {
      await openExercise(tester, 'spezial', 'Meine Spezialübung');
      await tester.tap(find.byTooltip('Bearbeiten'));
      await tester.pumpAndSettle();

      final field = find.byKey(const Key('exerciseVideoUrl'));
      expect(
        find.descendant(of: field, matching: find.text('https://youtu.be/abc')),
        findsOneWidget,
      );
      await tester.enterText(field, 'kein link');
      await tester.tap(find.byKey(const Key('saveExercise')));
      await tester.pumpAndSettle();
      expect(
        find.text('Bitte einen gültigen Link eingeben (https://…)'),
        findsOneWidget,
      );

      await tester.enterText(field, '');
      await tester.tap(find.byKey(const Key('saveExercise')));
      await tester.pumpAndSettle();
      // Back on the detail page, the own video button is gone.
      expect(find.widgetWithText(AppBar, 'Meine Spezialübung'), findsOneWidget);
      await showOnDetail(tester, find.byKey(const Key('youtubeSearch')));
      expect(find.byKey(const Key('openOwnVideo')), findsNothing);
      await unmountApp(tester);
    });
  });

  testWidgets('built-in exercises have no video link field', (tester) async {
    await openExercise(tester, 'kniebeuge', 'Kniebeuge');
    await tester.tap(find.byTooltip('Bearbeiten'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exerciseName')), findsOneWidget);
    expect(find.byKey(const Key('exerciseVideoUrl')), findsNothing);
    await unmountApp(tester);
  });
}
