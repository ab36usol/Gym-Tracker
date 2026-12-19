import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/app.dart';
import 'package:gym_tracker/core/platform/app_paths.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/main.dart' as app;
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../test/helpers/test_app.dart' show pageScrollable, tapTab;

class _TempAppPaths implements AppPaths {
  _TempAppPaths(this.dir);

  final Directory dir;

  @override
  Future<Directory> dataDirectory() async => dir;
}

Finder _byKeyPrefix(String prefix) => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith(prefix),
);

/// Taps a widget that appears only after real (background) database work,
/// which `pumpAndSettle` does not wait for.
Future<void> _tapWhenShown(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
  await tester.tap(finder);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app starts on the "Heute" page', (tester) async {
    await app.main();
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Heute'), findsOneWidget);
  });

  testWidgets('core flow: create exercise -> workout -> sets -> "Heute" '
      'heatmap shows the muscle -> progress shows a data point', (
    tester,
  ) async {
    final dir = await Directory.systemTemp.createTemp('gym_tracker_flow_');
    Intl.defaultLocale = 'de_DE';
    await initializeDateFormatting('de_DE');
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appPathsProvider.overrideWithValue(_TempAppPaths(dir))],
        child: const GymTrackerApp(),
      ),
    );
    await tester.pumpAndSettle();

    // First start: skip the introduction (shown once the database is open).
    await _tapWhenShown(tester, const Key('welcomeSkip'));
    await tester.pumpAndSettle();

    // 1. Create a custom exercise: lats primary, biceps secondary.
    await tapTab(tester, 'Übungen');
    await tester.tap(find.text('Übung anlegen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('exerciseName')), 'IT-Zug');
    final listPicker = find.byKey(const Key('muscleListPicker'));
    await tester.scrollUntilVisible(
      listPicker,
      200,
      scrollable: pageScrollable(),
    );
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
    expect(find.widgetWithText(AppBar, 'IT-Zug'), findsOneWidget);

    // 2. Start a workout and add the exercise.
    await tapTab(tester, 'Heute');
    await tester.tap(find.byKey(const Key('startWorkout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('addExercise')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exercisePickerSearch')),
      'IT-Zug',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'IT-Zug'));
    await tester.pumpAndSettle();

    // 3. Log one set: 10 × 40 kg, tick it, finish.
    await tester.enterText(
      find.descendant(
        of: _byKeyPrefix('weight_'),
        matching: find.byType(TextField),
      ),
      '40',
    );
    await tester.pumpAndSettle();
    await tester.tap(_byKeyPrefix('complete_').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('finishWorkout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmFinish')));
    await tester.pumpAndSettle();

    // Close the "Training gespeichert" dialog.
    await _tapWhenShown(tester, const Key('workoutDoneClose'));
    await tester.pumpAndSettle();

    // 4. "Heute": lats light red (1 exercise = 1/3), biceps secondary.
    expect(find.widgetWithText(AppBar, 'Heute'), findsOneWidget);
    final map = tester.widget<MuscleMap>(
      find.byKey(const Key('todayMuscleMap')),
    );
    expect(map.intensities[MuscleId.lats], closeTo(1 / 3, 1e-9));
    expect(map.intensities[MuscleId.biceps], closeTo(1 / 6, 1e-9));
    expect(tester.widget<Text>(find.byKey(const Key('summarySets'))).data, '1');

    // 5. Progress shows the data point: e1RM 40 × (1 + 10/30) = 53,3 kg.
    await tapTab(tester, 'Fortschritt');
    await tester.tap(find.text('Pro Übung'));
    await tester.pumpAndSettle();
    expect(find.text('IT-Zug'), findsWidgets);
    expect(
      tester.widget<Text>(find.byKey(const Key('chartLatest'))).data,
      '53,3 kg',
    );

    // Close the database before deleting its folder.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Best effort: Windows may still hold the file briefly.
    }
  });
}
