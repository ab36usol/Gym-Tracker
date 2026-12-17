import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/app.dart';
import 'package:gym_tracker/core/platform/app_icon_switcher.dart';
import 'package:gym_tracker/core/platform/app_paths.dart';
import 'package:gym_tracker/core/platform/backup_files.dart';
import 'package:gym_tracker/core/platform/image_sharer.dart';
import 'package:gym_tracker/core/platform/reminder_scheduler.dart';
import 'package:gym_tracker/core/platform/rest_notifications.dart';
import 'package:gym_tracker/core/platform/url_opener.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/exercises/exercise_guide.dart';
import 'package:gym_tracker/domain/reminders/training_reminders.dart';
import 'package:gym_tracker/domain/settings/app_icon_style.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/widgets/muscle_map/body_geometry.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/test_database.dart';

/// Everything a widget test needs, prepared OUTSIDE the fake-async zone of
/// `testWidgets` (call [createTestEnv] from `setUp`, [TestEnv.dispose] from
/// `tearDown`).
class TestEnv {
  TestEnv._(this.db, this.geometry, this.guides, this.dataDir);

  final AppDatabase db;
  final MuscleMapGeometry geometry;
  final Map<String, ExerciseGuide> guides;

  /// Records opened links instead of launching a browser.
  final FakeUrlOpener urlOpener = FakeUrlOpener();

  /// Replaces the save/open file dialogs.
  final FakeBackupFiles backupFiles = FakeBackupFiles();

  /// Records launcher icon changes (behaves like Android).
  final FakeAppIconSwitcher appIcons = FakeAppIconSwitcher();

  /// Records shared images instead of opening the share sheet (Android).
  final FakeImageSharer imageSharer = FakeImageSharer();

  /// Records rest notification calls (behaves like Android).
  final FakeRestNotifications restNotifications = FakeRestNotifications();
  final FakeReminderScheduler reminders = FakeReminderScheduler();

  /// Temporary app data directory (safety backups land here).
  final Directory dataDir;

  /// Fixed "now" for the app under test (a Wednesday evening).
  final FakeClock clock = FakeClock(DateTime(2026, 12, 16, 18));

  List<Override> get overrides => [
    appDatabaseProvider.overrideWithValue(db),
    muscleMapGeometryProvider.overrideWith((ref) async => geometry),
    exerciseGuidesProvider.overrideWith((ref) async => guides),
    urlOpenerProvider.overrideWithValue(urlOpener),
    backupFilesProvider.overrideWithValue(backupFiles),
    appIconSwitcherProvider.overrideWithValue(appIcons),
    restNotificationsProvider.overrideWithValue(restNotifications),
    reminderSchedulerProvider.overrideWithValue(reminders),
    imageSharerProvider.overrideWithValue(imageSharer),
    appPathsProvider.overrideWithValue(FixedAppPaths(dataDir)),
    clockProvider.overrideWithValue(clock),
    // Finite stream: no periodic timer, so pumpAndSettle can settle.
    clockTickProvider.overrideWith((ref) => Stream.value(clock.now())),
  ];

  Future<void> dispose() async {
    await db.close();
    if (dataDir.existsSync()) await dataDir.delete(recursive: true);
  }
}

class FixedAppPaths implements AppPaths {
  const FixedAppPaths(this.directory);

  final Directory directory;

  @override
  Future<Directory> dataDirectory() async => directory;
}

class FakeAppIconSwitcher implements AppIconSwitcher {
  final List<AppIconStyle> applied = [];

  @override
  bool get isSupported => true;

  @override
  Future<void> apply(AppIconStyle style) async => applied.add(style);
}

class FakeImageSharer implements ImageSharer {
  /// Shared images: file name → PNG bytes.
  final Map<String, Uint8List> shared = {};
  String? lastText;

  @override
  bool get opensShareSheet => true;

  @override
  Future<bool> share(
    Uint8List png, {
    required String fileName,
    required String text,
  }) async {
    shared[fileName] = png;
    lastText = text;
    return true;
  }
}

class FakeRestNotifications implements RestNotifications {
  /// Calls in order: `permission`, `schedule <endsAt>`, `cancel`.
  final List<String> calls = [];

  @override
  bool get isSupported => true;

  @override
  Future<void> requestPermission() async => calls.add('permission');

  @override
  Future<void> schedule(DateTime endsAt) async =>
      calls.add('schedule ${endsAt.toIso8601String()}');

  @override
  Future<void> cancel() async => calls.add('cancel');
}

class FakeReminderScheduler implements ReminderScheduler {
  /// Every list handed to [sync], in order.
  final List<List<TrainingReminder>> synced = [];
  int permissionRequests = 0;

  List<TrainingReminder>? get last => synced.lastOrNull;

  @override
  bool get isSupported => true;

  @override
  Future<void> requestPermission() async => permissionRequests++;

  @override
  Future<void> sync(List<TrainingReminder> reminders) async =>
      synced.add(reminders);
}

class FakeBackupFiles implements BackupFiles {
  /// Content returned by [pick] (null = dialog cancelled).
  String? fileToPick;

  /// Files "saved" via the save dialog, by file name.
  final Map<String, String> saved = {};

  @override
  Future<String?> pick() async => fileToPick;

  @override
  Future<bool> save({required String fileName, required String content}) async {
    saved[fileName] = content;
    return true;
  }
}

class FakeUrlOpener implements UrlOpener {
  final List<Uri> opened = [];

  /// Result returned by [open] (simulate "no app can open this").
  bool succeed = true;

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return succeed;
  }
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
  // Existing tests start in the app, not in the welcome intro
  // (onboarding tests delete this row again).
  await db
      .into(db.appSettings)
      .insert(
        AppSettingsCompanion.insert(
          key: UserPreferences.onboardingDoneKey,
          value: 'true',
        ),
      );
  final guides = parseExerciseGuides(
    await File(kExerciseGuideAsset).readAsString(),
  );
  final dataDir = await Directory.systemTemp.createTemp('gym_tracker_test');
  return TestEnv._(db, await loadTestGeometry(), guides, dataDir);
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
