import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/constants/app_info.dart';
import 'package:gym_tracker/data/repositories/backup_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/backup/backup_models.dart';
import 'package:gym_tracker/domain/settings/app_icon_style.dart';
import 'package:gym_tracker/features/settings/application/backup_service.dart';
import 'package:gym_tracker/features/settings/presentation/settings_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/backup_sample.dart';
import '../../data/test_database.dart';
import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await createTestEnv());
  tearDown(() => env.dispose());

  /// A valid backup file made from another database with sample data.
  Future<String> sampleBackupFile() async {
    final other = createTestDatabase();
    await fillBackupSample(other);
    final data = await BackupRepository(other)
        .exportAll(now: DateTime(2026, 12, 15, 20));
    await other.close();
    return encodeBackup(data);
  }

  Future<void> openSettings(WidgetTester tester) async {
    await pumpTestApp(tester, env);
    await tester.tap(find.byKey(const Key('openSettings')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Einstellungen'), findsOneWidget);
  }

  Future<void> tapTile(WidgetTester tester, String key) async {
    final tile = find.byKey(Key(key));
    // The shell tabs below stay alive: scroll the settings list itself.
    final list = find
        .descendant(
          of: find.byType(SettingsPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(tile, 200, scrollable: list);
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the app version and opens the GitHub releases', (
    tester,
  ) async {
    await openSettings(tester);
    await tapTile(tester, 'appVersion');
    expect(find.text('Version $kAppVersion'), findsOneWidget);
    expect(env.urlOpener.opened, [kReleasesUri]);
  });

  group('BackupService', () {
    late BackupService service;

    setUp(() {
      service = BackupService(
        repository: BackupRepository(env.db),
        workouts: WorkoutRepository(env.db, clock: env.clock.now),
        files: env.backupFiles,
        paths: FixedAppPaths(env.dataDir),
        clock: env.clock,
      );
    });

    test('export saves a dated backup file', () async {
      expect(await service.exportToFile(), isTrue);
      final content =
          env.backupFiles.saved['gym-tracker-sicherung-2026-12-16.json']!;
      expect(decodeBackup(content).exportedAt, env.clock.now());
    });

    test('import keeps a safety copy of the replaced data', () async {
      env.backupFiles.fileToPick = await sampleBackupFile();
      final data = (await service.pickBackup())!;
      final safety = await service.importBackup(data);

      expect(safety.path, contains('backups'));
      // The copy holds the data from BEFORE the import (no sessions yet).
      expect(decodeBackup(await safety.readAsString()).sessions, isEmpty);
      expect(await env.db.select(env.db.workoutSessions).get(), hasLength(1));
    });

    test('only the newest safety copies are kept', () async {
      final data = decodeBackup(await sampleBackupFile());
      for (var i = 0; i < kSafetyBackupsToKeep + 2; i++) {
        env.clock.current = DateTime(2026, 12, 16, 18, i);
        await service.importBackup(data);
      }
      final copies = Directory('${env.dataDir.path}/backups').listSync();
      expect(copies, hasLength(kSafetyBackupsToKeep));
      expect(
        copies.map((f) => f.path).any((p) => p.endsWith('18-00-00.json')),
        isFalse,
      );
    });

    test('detects a running workout', () async {
      expect(await service.hasRunningWorkout(), isFalse);
      await WorkoutRepository(env.db, clock: env.clock.now).startSession();
      expect(await service.hasRunningWorkout(), isTrue);
    });
  });

  testWidgets('theme and training defaults can be changed', (tester) async {
    await openSettings(tester);

    await tester.tap(find.text('Dunkel'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(SettingsPage))).brightness,
      Brightness.dark,
    );

    await tester.tap(find.byKey(const Key('rest_120')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChoiceChip>(find.byKey(const Key('rest_120'))).selected,
      isTrue,
    );
    expect(find.text('2:00 min'), findsOneWidget);
    expect(find.text('45 s'), findsOneWidget);
    await unmountApp(tester);
  });

  testWidgets('app icon can be changed (muscle icon not offered yet)', (
    tester,
  ) async {
    await openSettings(tester);
    expect(find.byKey(const Key('appIcon_muscle')), findsNothing);
    await tester.tap(find.byKey(const Key('appIcon_kettlebell')));
    await tester.pumpAndSettle();
    expect(env.appIcons.applied.last, AppIconStyle.kettlebell);
    expect(
      find.text(
        'Das neue Icon erscheint in einigen Sekunden auf dem Startbildschirm.',
      ),
      findsOneWidget,
    );
    await unmountApp(tester);
  });

  testWidgets('rest notifications can be switched off and on', (tester) async {
    await openSettings(tester);
    SwitchListTile toggle() =>
        tester.widget(find.byKey(const Key('restNotifications')));

    await tapTile(tester, 'restNotifications');
    expect(toggle().value, isFalse);
    expect(env.restNotifications.calls, isEmpty);

    await tapTile(tester, 'restNotifications');
    expect(toggle().value, isTrue);
    // Switching on asks for the permission (Android 13+).
    expect(env.restNotifications.calls, ['permission']);
    await unmountApp(tester);
  });

  testWidgets('rest timer can be switched off completely', (tester) async {
    await openSettings(tester);
    expect(find.byKey(const Key('rest_90')), findsOneWidget);

    await tapTile(tester, 'restTimerEnabled');
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('restTimerEnabled')))
          .value,
      isFalse,
    );
    expect(
      find.textContaining('Du teilst deine Pausen selbst ein'),
      findsOneWidget,
    );
    // Rest time and notification settings are hidden while it is off.
    expect(find.byKey(const Key('rest_90')), findsNothing);
    expect(find.byKey(const Key('restNotifications')), findsNothing);

    await tapTile(tester, 'restTimerEnabled');
    expect(find.byKey(const Key('rest_90')), findsOneWidget);
    await unmountApp(tester);
  });

  testWidgets('export writes a backup file', (tester) async {
    await openSettings(tester);
    await tapTile(tester, 'exportBackup');
    expect(find.text('Sicherung gespeichert'), findsOneWidget);
    expect(env.backupFiles.saved.keys, [
      'gym-tracker-sicherung-2026-12-16.json',
    ]);
    await unmountApp(tester);
  });

  testWidgets('an invalid file shows a clear message', (tester) async {
    env.backupFiles.fileToPick = '{"format": "irgendwas"}';
    await openSettings(tester);
    await tapTile(tester, 'importBackup');
    expect(
      find.text('Die Datei ist keine Sicherung dieser App.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('confirmImport')), findsNothing);
    await unmountApp(tester);
  });

  group('with a backup file', () {
    setUp(() async => env.backupFiles.fileToPick = await sampleBackupFile());

    testWidgets('import asks first and then restores the data', (tester) async {
      await openSettings(tester);
      await tapTile(tester, 'importBackup');

      expect(
        find.text('Sicherung vom Di., 15.12.2026, 20:00 Uhr:'),
        findsOneWidget,
      );
      expect(
        find.text(
          '1 Training (5 Sätze)\n1 Plan\n1 eigene Übung\n2 geplante Termine'
          '\n3 Körpermaße',
        ),
        findsOneWidget,
      );
      // The safety copy is written with real file IO: alternate real waiting
      // and pumping until the import has finished.
      await tester.tap(find.byKey(const Key('confirmImport')));
      final done = find.text('Sicherung wiederhergestellt');
      for (var i = 0; i < 100 && done.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('Sicherung wiederhergestellt'), findsOneWidget);
      // The imported settings apply immediately (sample uses dark mode).
      expect(
        Theme.of(tester.element(find.byType(SettingsPage))).brightness,
        Brightness.dark,
      );

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tapTab(tester, 'Pläne');
      expect(find.text('PPL'), findsOneWidget);
      await unmountApp(tester);
    });

    testWidgets('cancelling the dialog keeps the data', (tester) async {
      await openSettings(tester);
      await tapTile(tester, 'importBackup');
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(find.text('Sicherung wiederhergestellt'), findsNothing);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tapTab(tester, 'Pläne');
      expect(find.text('PPL'), findsNothing);
      await unmountApp(tester);
    });
  });

  group('during a running workout', () {
    setUp(() async {
      await WorkoutRepository(env.db, clock: env.clock.now).startSession();
      env.backupFiles.fileToPick = await sampleBackupFile();
    });

    testWidgets('import is blocked', (tester) async {
      await openSettings(tester);
      await tapTile(tester, 'importBackup');
      expect(
        find.text('Bitte zuerst das laufende Training beenden.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('confirmImport')), findsNothing);
      await unmountApp(tester);
    });
  });
}
