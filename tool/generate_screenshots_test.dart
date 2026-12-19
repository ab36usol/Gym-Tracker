// Generates the README screenshots from the real app with DEMO data (never
// personal data). Run after visible UI changes:
//
//   flutter test tool/generate_screenshots_test.dart
//
// Writes docs/screenshots/<name>.png (phone size 390 × 844, 2.5×).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/app.dart';
import 'package:gym_tracker/core/router/app_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/body_repository.dart';
import 'package:gym_tracker/data/repositories/plan_repository.dart';
import 'package:gym_tracker/data/repositories/schedule_repository.dart';
import 'package:gym_tracker/data/repositories/settings_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';
import 'package:material_ui/material_ui.dart';

import '../test/data/test_database.dart';
import '../test/helpers/test_app.dart';

const _outDir = 'docs/screenshots';
const _logicalSize = Size(390, 844);
const _pixelRatio = 2.5;
const _shotKey = Key('screenshot');

Future<void> _loadFonts() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT'] ?? r'C:\Users\Alexa\flutter'}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> font(String file) async =>
      ByteData.sublistView(await File('$dir/$file').readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final f in [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
    'roboto-light.ttf',
  ]) {
    roboto.addFont(font(f));
  }
  await roboto.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(font('materialicons-regular.otf'))).load();
}

/// Ten weeks of Push / Pull / Beine (Mon / Wed / Fri) with steady progress,
/// a lot of curls ("Bizeps Enjoyer") and upcoming plans in the calendar.
/// [today] adds this morning's finished pull training.
Future<void> _seedDemo(AppDatabase db, {required bool today}) async {
  Future<int> id(String key) => seededExerciseId(db, key);
  final plans = PlanRepository(db);
  final plan = await plans.createPlan(
    'Push / Pull / Beine',
    note: '3 Tage pro Woche',
  );

  // (exercise key, sets, reps, start weight, weekly increase)
  final days = <String, List<(String, int, int, double, double)>>{
    'Push': [
      ('bench_press', 4, 8, 62.5, 2.5),
      ('incline_dumbbell_press', 3, 10, 22, 1),
      ('overhead_press', 3, 8, 40, 1.25),
      ('lateral_raise', 3, 12, 8, 0.5),
      ('barbell_curl', 3, 10, 30, 1.25),
    ],
    'Pull': [
      ('lat_pulldown', 4, 10, 55, 2.5),
      ('barbell_row', 4, 8, 60, 2.5),
      ('face_pull', 3, 15, 20, 1),
      ('barbell_curl', 4, 10, 30, 1.25),
      ('hammer_curl', 3, 12, 14, 0.5),
    ],
    'Beine': [
      ('squat', 4, 6, 80, 2.5),
      ('romanian_deadlift', 3, 8, 70, 2.5),
      ('leg_press', 3, 12, 140, 5),
      ('standing_calf_raise', 3, 15, 60, 2.5),
    ],
  };
  final dayIds = <String, int>{};
  for (final MapEntry(key: name, value: exercises) in days.entries) {
    final dayId = await plans.addDay(plan, name);
    dayIds[name] = dayId;
    for (final (key, sets, reps, start, _) in exercises) {
      await plans.addExercise(
        dayId,
        await id(key),
        targetSets: sets,
        targetReps: reps,
        targetWeight: start,
      );
    }
  }

  final monday = DateTime(2026, 12, 14);
  Future<void> train(DateTime start, String day, int week, int minutes) async {
    final repo = WorkoutRepository(db, clock: () => start);
    final s = await repo.startSession(planDayId: dayIds[day]);
    for (final (i, (key, sets, reps, startWeight, step))
        in days[day]!.indexed) {
      final exerciseId = await id(key);
      final weight = startWeight + step * week;
      for (var n = 0; n < sets; n++) {
        await repo.addSet(
          sessionId: s,
          exerciseId: exerciseId,
          exercisePosition: i,
          reps: n == sets - 1 ? reps - 1 : reps,
          weight: weight,
        );
      }
    }
    await repo.finishSession(s, endedAt: start.add(Duration(minutes: minutes)));
  }

  for (var week = 0; week <= 9; week++) {
    final start = DateTime(
      monday.year,
      monday.month,
      monday.day - 7 * (10 - week),
    );
    await train(start.add(const Duration(hours: 18)), 'Push', week, 68);
    await train(
      DateTime(start.year, start.month, start.day + 2, 18, 30),
      'Pull',
      week,
      62,
    );
    await train(
      DateTime(start.year, start.month, start.day + 4, 17),
      'Beine',
      week,
      74,
    );
  }
  await train(monday.add(const Duration(hours: 18)), 'Push', 10, 71);
  if (today) {
    await train(DateTime(2026, 12, 16, 7), 'Pull', 10, 66);
  }

  final schedule = ScheduleRepository(db);
  await schedule.add(
    date: DateTime(2026, 12, 18),
    timeOfDayMinutes: 17 * 60,
    planDayId: dayIds['Beine'],
  );
  await schedule.add(
    date: DateTime(2026, 12, 21),
    timeOfDayMinutes: 18 * 60,
    planDayId: dayIds['Push'],
  );
  await schedule.add(
    date: DateTime(2026, 12, 23),
    timeOfDayMinutes: 18 * 60 + 30,
    planDayId: dayIds['Pull'],
    note: 'Mit Tom',
  );

  // Body weight: slow cut from 84 to ~81,5 kg with daily fluctuation,
  // waist every two weeks.
  final body = BodyRepository(db);
  const noise = [0.3, -0.2, 0.5, -0.4, 0.1, 0.4, -0.3, 0.2, -0.1, 0.0];
  for (var i = 0; i < 30; i++) {
    // 30 weigh-ins spread over 28.09.–16.12. (79 days).
    final day = DateTime(2026, 9, 28 + (i * 79 / 29).round());
    await body.saveDay(day, {
      BodyMetric.weight: double.parse(
        (84 - i * 0.085 + noise[i % noise.length]).toStringAsFixed(1),
      ),
      if (i % 7 == 0) BodyMetric.waist: 89 - i / 7,
      if (i % 7 == 0) BodyMetric.bodyFat: 19 - i / 14,
    });
  }
}

Future<void> _pumpApp(WidgetTester tester, TestEnv env) async {
  // Real elevation shadows instead of the black test outlines (reset before
  // the test ends, the framework checks it).
  debugDisableShadows = false;
  addTearDown(() => debugDisableShadows = true);
  tester.view.physicalSize = _logicalSize;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(() => unmountApp(tester));
  await tester.pumpWidget(
    RepaintBoundary(
      key: _shotKey,
      child: ProviderScope(
        overrides: env.overrides,
        child: const GymTrackerApp(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _go(WidgetTester tester, String location) async {
  ProviderScope.containerOf(tester.element(find.byType(GymTrackerApp)))
      .read(appRouterProvider)
      .go(location);
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_shotKey),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_outDir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  late TestEnv env;

  setUpAll(_loadFonts);
  tearDown(() => env.dispose());

  group('history with today\'s training', () {
    setUp(() async {
      env = await createTestEnv();
      await _seedDemo(env.db, today: true);
    });

    testWidgets('screens', (tester) async {
      await _pumpApp(tester, env);
      await _shot(tester, '1_heute');

      // Weekly goal + recovery map further down on "Heute".
      final goal = find.byKey(const Key('weeklyGoalCard'));
      await tester.scrollUntilVisible(
        goal,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(tester.element(goal));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Erholung'));
      await tester.pumpAndSettle();
      await _shot(tester, '14_erholung');
      await tester.scrollUntilVisible(
        find.byKey(const Key('shareToday')),
        -300,
        scrollable: find.byType(Scrollable).first,
      );

      // The share image itself (as sent via messenger) + its preview page.
      await tester.ensureVisible(find.byKey(const Key('shareToday')));
      await tester.tap(find.byKey(const Key('shareToday')));
      await tester.pumpAndSettle();
      await _shot(tester, '9_teilen');
      await tester.tap(find.byKey(const Key('shareImage')));
      for (var i = 0; i < 50 && env.imageSharer.shared.isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      File('$_outDir/teilen_bild.png')
          .writeAsBytesSync(env.imageSharer.shared.values.single);
      await tester.tap(find.byTooltip('Zurück'));
      await tester.pumpAndSettle();

      await tapTab(tester, 'Fortschritt');
      await _shot(tester, '2_statistik');

      // The statistics share image.
      await tester.tap(find.byKey(const Key('shareStats')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shareImage')));
      for (var i = 0; i < 50 && env.imageSharer.shared.length < 2; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      File('$_outDir/statistik_bild.png').writeAsBytesSync(
        env.imageSharer.shared.entries
            .firstWhere((e) => e.key.startsWith('statistik_'))
            .value,
      );
      await tester.tap(find.byTooltip('Zurück'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('progressView_exercise')));
      await tester.pumpAndSettle();
      final bench = await tester.runAsync(
        () => seededExerciseId(env.db, 'bench_press'),
      );
      await tester.tap(find.byKey(const Key('progressExercisePicker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('progressExercise_$bench')));
      await tester.pumpAndSettle();
      await _shot(tester, '3_fortschritt');

      await tester.tap(find.byKey(const Key('progressView_body')));
      await tester.pumpAndSettle();
      await _shot(tester, '12_koerper');

      await _go(tester, AppRoutes.achievements);
      await _shot(tester, '13_abzeichen');

      await tapTab(tester, 'Kalender');
      await _shot(tester, '5_kalender');

      await tapTab(tester, 'Pläne');
      await tester.tap(find.text('Push / Pull / Beine'));
      await tester.pumpAndSettle();
      await _shot(tester, '6_plan');

      await _go(tester, AppRoutes.exerciseDetail(bench!));
      await _shot(tester, '7_uebung');

      await _go(tester, AppRoutes.settings);
      // Start the picture at the "App-Icon" section.
      final section = find.text('App-Icon');
      await tester.runAsync(
        () => Scrollable.ensureVisible(tester.element(section)),
      );
      await tester.pumpAndSettle();
      await _shot(tester, '8_einstellungen');
    });
  });

  group('running workout', () {
    late int bench;
    setUp(() async {
      env = await createTestEnv();
      await _seedDemo(env.db, today: false);
      bench = await seededExerciseId(env.db, 'bench_press');
      final incline = await seededExerciseId(env.db, 'incline_dumbbell_press');
      final repo = WorkoutRepository(
        env.db,
        clock: () => DateTime(2026, 12, 16, 17, 24),
      );
      final pushDay = (await PlanRepository(
        env.db,
      ).getPlans()).first.days.first.id;
      final s = await repo.startSession(planDayId: pushDay);
      await repo.addSet(
        sessionId: s,
        exerciseId: bench,
        reps: 10,
        weight: 40,
        isWarmup: true,
      );
      await repo.addSet(sessionId: s, exerciseId: bench, reps: 8, weight: 87.5);
      await repo.addSet(
        sessionId: s,
        exerciseId: bench,
        reps: 8,
        weight: 90,
        completed: false,
      );
      for (var i = 0; i < 3; i++) {
        await repo.addSet(
          sessionId: s,
          exerciseId: incline,
          exercisePosition: 1,
          reps: 10,
          weight: 32,
          completed: false,
        );
      }
    });

    testWidgets('new record', (tester) async {
      await _pumpApp(tester, env);
      await tester.tap(find.text('Training fortsetzen'));
      await tester.pumpAndSettle();
      final complete = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('complete_'),
      );
      await tester.tap(complete.at(2));
      // Banner + confetti mid-animation.
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _shot(tester, '4_training');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });
  });

  group('workout extras', () {
    setUp(() async {
      env = await createTestEnv();
      await _seedDemo(env.db, today: false);
      await SettingsRepository(env.db)
          .update((p) => p.copyWith(oneSided: true));
      final butterfly = await seededExerciseId(env.db, 'pec_deck');
      final curl = await seededExerciseId(env.db, 'cable_curl');
      final repo = WorkoutRepository(
        env.db,
        clock: () => DateTime(2026, 12, 16, 17, 30),
      );
      final s = await repo.startSession();
      for (final (reps, rpe) in [(12, 7.0), (12, 8.5), (10, null)]) {
        await repo.addSet(
          sessionId: s,
          exerciseId: butterfly,
          reps: reps,
          weight: 45,
          rpe: rpe,
        );
      }
      for (var i = 0; i < 2; i++) {
        await repo.addSet(
          sessionId: s,
          exerciseId: curl,
          exercisePosition: 1,
          reps: 12,
          weight: 12.5,
          side: TrainedSide.left,
          completed: false,
        );
      }
    });

    testWidgets('smileys, sides and search', (tester) async {
      await _pumpApp(tester, env);
      await tester.tap(find.text('Training fortsetzen'));
      await tester.pumpAndSettle();
      await _shot(tester, '16_smileys');
      await tester.scrollUntilVisible(
        find.byKey(const Key('addExercise')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.byKey(const Key('addExercise')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('exercisePickerSearch')),
        'kurzhantel brust',
      );
      await tester.pumpAndSettle();
      await _shot(tester, '17_suche');
    });
  });

  group('cardio workout', () {
    setUp(() async {
      env = await createTestEnv();
      await _seedDemo(env.db, today: false);
      final running = await seededExerciseId(env.db, 'running');
      final plank = await seededExerciseId(env.db, 'plank');
      final repo = WorkoutRepository(
        env.db,
        clock: () => DateTime(2026, 12, 16, 17, 30),
      );
      final s = await repo.startSession();
      await repo.addSet(
        sessionId: s,
        exerciseId: running,
        reps: 0,
        weight: 0,
        durationSeconds: 25 * 60,
        distanceMeters: 5200,
      );
      await repo.addSet(
        sessionId: s,
        exerciseId: plank,
        exercisePosition: 1,
        reps: 0,
        weight: 0,
        durationSeconds: 50,
      );
      for (var i = 0; i < 2; i++) {
        await repo.addSet(
          sessionId: s,
          exerciseId: plank,
          exercisePosition: 1,
          reps: 0,
          weight: 0,
          durationSeconds: 50,
          completed: false,
        );
      }
    });

    testWidgets('stopwatch', (tester) async {
      await _pumpApp(tester, env);
      await tester.tap(find.text('Training fortsetzen'));
      await tester.pumpAndSettle();
      // Started 37 s before the (fixed) displayed time.
      final now = env.clock.current;
      env.clock.current = now.subtract(const Duration(seconds: 37));
      await tester.tap(
        find
            .byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(
                    'startStopwatch_',
                  ),
            )
            .first,
      );
      env.clock.current = now;
      await tester.pumpAndSettle();
      await _shot(tester, '15_cardio');
    });
  });

  group('first start', () {
    setUp(() async {
      env = await createTestEnv();
      await (env.db.delete(
        env.db.appSettings,
      )..where((s) => s.key.equals(UserPreferences.onboardingDoneKey))).go();
    });

    testWidgets('welcome and templates', (tester) async {
      await _pumpApp(tester, env);
      await _shot(tester, '10_willkommen');

      await _go(tester, AppRoutes.planTemplates);
      await tester.tap(find.byKey(const Key('templateDetails_full_body')));
      await tester.pumpAndSettle();
      await _shot(tester, '11_vorlagen');
    });
  });
}
