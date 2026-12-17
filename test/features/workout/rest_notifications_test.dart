import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/settings_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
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
    // Running workout with one open bench set.
    final repo = WorkoutRepository(env.db, clock: env.clock.now);
    final s = await repo.startSession();
    await repo.addPrefilledSets(
      sessionId: s,
      exerciseId: bench,
      exercisePosition: 0,
      sets: [const SetValues(reps: 10, weight: 60.0)],
    );
  });
  tearDown(() => env.dispose());

  /// Opens the running workout and ticks its first set (90 s rest).
  Future<void> startRest(WidgetTester tester) async {
    await pumpTestApp(tester, env);
    await tester.tap(find.text('Training fortsetzen'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('complete_'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pause 1:30'), findsOneWidget);
  }

  void setLifecycle(WidgetTester tester, List<AppLifecycleState> states) {
    for (final s in states) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
  }

  testWidgets('rest in the background: permission, countdown until the '
      'end of the rest, removed when the app is back', (tester) async {
    await startRest(tester);
    expect(env.restNotifications.calls, ['permission']);

    setLifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    await tester.pump();
    expect(env.restNotifications.calls, [
      'permission',
      'schedule ${env.clock.now().add(const Duration(seconds: 90)).toIso8601String()}',
    ]);

    setLifecycle(tester, [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pump();
    expect(env.restNotifications.calls.last, 'cancel');
  });

  testWidgets('no notification without a running rest', (tester) async {
    await startRest(tester);
    await tester.tap(find.byKey(const Key('restTimerClose')));
    await tester.pumpAndSettle();

    setLifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]);
    await tester.pump();
    expect(env.restNotifications.calls, ['permission']);
  });

  group('switched off in the settings', () {
    setUp(() async {
      await SettingsRepository(env.db)
          .save(const UserPreferences(restNotifications: false));
    });

    testWidgets('neither permission nor notification', (tester) async {
      await startRest(tester);
      setLifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]);
      await tester.pump();
      expect(env.restNotifications.calls, isEmpty);
    });
  });

  group('rest timer switched off in the settings', () {
    setUp(() async {
      await SettingsRepository(env.db)
          .save(const UserPreferences(restTimerEnabled: false));
    });

    testWidgets('ticking a set starts no timer and no notification', (
      tester,
    ) async {
      await pumpTestApp(tester, env);
      await tester.tap(find.text('Training fortsetzen'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('complete_'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1/1'), findsOneWidget);
      expect(find.byKey(const Key('restTimerText')), findsNothing);

      setLifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]);
      await tester.pump();
      expect(env.restNotifications.calls, isEmpty);
    });
  });
}
