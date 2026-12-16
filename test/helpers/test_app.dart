import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/app.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/widgets/muscle_map/body_geometry.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/test_database.dart';

/// Everything a widget test needs, prepared OUTSIDE the fake-async zone of
/// `testWidgets` (call [createTestEnv] from `setUp`, [TestEnv.dispose] from
/// `tearDown`).
class TestEnv {
  TestEnv._(this.db, this.geometry);

  final AppDatabase db;
  final MuscleMapGeometry geometry;

  /// Fixed "now" for the app under test (a Wednesday evening).
  final FakeClock clock = FakeClock(DateTime(2026, 12, 16, 18));

  List<Override> get overrides => [
    appDatabaseProvider.overrideWithValue(db),
    muscleMapGeometryProvider.overrideWith((ref) async => geometry),
    clockProvider.overrideWithValue(clock),
    // Finite stream: no periodic timer, so pumpAndSettle can settle.
    clockTickProvider.overrideWith((ref) => Stream.value(clock.now())),
  ];

  Future<void> dispose() => db.close();
}

class FakeClock implements Clock {
  FakeClock(this.current);

  DateTime current;

  @override
  DateTime now() => current;
}

Future<MuscleMapGeometry> loadTestGeometry() async => MuscleMapGeometry(
  front: parseBodySvg(await File(BodyView.front.asset).readAsString()),
  back: parseBodySvg(await File(BodyView.back.asset).readAsString()),
);

Future<TestEnv> createTestEnv() async {
  Intl.defaultLocale = 'de_DE';
  await initializeDateFormatting('de_DE');
  final db = createTestDatabase();
  await db.select(db.exercises).get(); // opens + seeds the database now
  return TestEnv._(db, await loadTestGeometry());
}

/// Pumps the whole app at [size] (logical pixels).
Future<void> pumpTestApp(
  WidgetTester tester,
  TestEnv env, {
  Size size = const Size(400, 850),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // Always unmount, even when the test fails – otherwise open drift streams
  // keep the next test waiting.
  addTearDown(() => unmountApp(tester));
  await tester.pumpWidget(
    ProviderScope(overrides: env.overrides, child: const GymTrackerApp()),
  );
  await tester.pumpAndSettle();
}

/// The vertical page list (not the Scrollables inside text fields).
Finder pageScrollable() => find
    .descendant(
      of: find.byType(ListView).last,
      matching: find.byType(Scrollable),
    )
    .first;

/// Unmounts the app so drift stream subscriptions are cancelled before the
/// test ends (avoids "pending timer" failures).
Future<void> unmountApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 10));
}

/// Taps a main navigation destination (bottom bar or rail) by its label.
Future<void> tapTab(WidgetTester tester, String label) async {
  final nav = find.byWidgetPredicate(
    (w) => w is NavigationBar || w is NavigationRail,
  );
  await tester.tap(find.descendant(of: nav, matching: find.text(label)));
  await tester.pumpAndSettle();
}
