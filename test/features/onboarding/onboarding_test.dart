import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/plan_repository.dart';
import 'package:gym_tracker/data/repositories/settings_repository.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:gym_tracker/features/onboarding/presentation/welcome_page.dart';
import 'package:gym_tracker/features/plans/presentation/plan_detail_page.dart';
import 'package:gym_tracker/features/plans/presentation/plan_templates_page.dart';
import 'package:gym_tracker/features/settings/presentation/settings_page.dart';
import 'package:gym_tracker/features/today/presentation/today_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;

  /// Fresh install: no onboarding flag (createTestEnv sets it).
  Future<void> freshInstall() async {
    env = await createTestEnv();
    await (env.db.delete(
      env.db.appSettings,
    )..where((s) => s.key.equals(UserPreferences.onboardingDoneKey))).go();
  }

  tearDown(() => env.dispose());

  Future<bool> onboardingDone(WidgetTester tester) async =>
      (await tester.runAsync(() => SettingsRepository(env.db).get()))!
          .onboardingDone;

  group('fresh install', () {
    setUp(freshInstall);

    testWidgets('shows the intro; template choice creates a plan', (
      tester,
    ) async {
      await pumpTestApp(tester, env);
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.text('Willkommen beim Gym Tracker'), findsOneWidget);

      await tester.tap(find.byKey(const Key('welcomeNext')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('welcomeBackupHint')), findsOneWidget);

      await tester.tap(find.byKey(const Key('welcomeNext')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('welcomeNext')), findsNothing);
      await tester.tap(find.byKey(const Key('welcomeTemplates')));
      await tester.pumpAndSettle();
      expect(find.byType(PlanTemplatesPage), findsOneWidget);
      expect(await onboardingDone(tester), isTrue);

      final use = find.byKey(const Key('useTemplate_push_pull_legs'));
      await tester.scrollUntilVisible(
        use,
        200,
        scrollable: find
            .descendant(
              of: find.byType(PlanTemplatesPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(use);
      await tester.pumpAndSettle();
      await tester.tap(use);
      // The copy runs in a drift transaction (real async).
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PlanDetailPage), findsOneWidget);
      expect(
        find.textContaining('„Push / Pull / Beine“ wurde'),
        findsOneWidget,
      );
      for (final day in ['Push', 'Pull', 'Beine']) {
        expect(find.text(day), findsOneWidget);
      }
      final plans = await tester.runAsync(
        () => PlanRepository(env.db).getPlans(),
      );
      expect(plans!.single.days.first.exercises, hasLength(6));
    });

    testWidgets('skip goes to "Heute" and is remembered', (tester) async {
      await pumpTestApp(tester, env);
      await tester.tap(find.byKey(const Key('welcomeSkip')));
      await tester.pumpAndSettle();
      expect(find.byType(TodayPage), findsOneWidget);
      expect(find.byType(WelcomePage), findsNothing);
      expect(await onboardingDone(tester), isTrue);
    });

    testWidgets('"Ohne Plan loslegen" on the last page', (tester) async {
      await pumpTestApp(tester, env);
      await tester.drag(find.byType(PageView), const Offset(-500, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PageView), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('welcomeSkip')).hitTestable(), findsNothing);
      await tester.tap(find.byKey(const Key('welcomeStart')));
      await tester.pumpAndSettle();
      expect(find.byType(TodayPage), findsOneWidget);
      expect(await onboardingDone(tester), isTrue);
    });
  });

  group('existing user', () {
    setUp(() async {
      await freshInstall();
      await PlanRepository(env.db).createPlan('Mein Plan');
    });

    testWidgets('an update with existing data skips the intro', (tester) async {
      await pumpTestApp(tester, env);
      expect(find.byType(WelcomePage), findsNothing);
      expect(find.byType(TodayPage), findsOneWidget);
      expect(await onboardingDone(tester), isTrue);
    });
  });

  group('after onboarding', () {
    setUp(() async => env = await createTestEnv());

    testWidgets('no intro; plans page offers the templates', (tester) async {
      await pumpTestApp(tester, env);
      expect(find.byType(WelcomePage), findsNothing);
      await tapTab(tester, 'Pläne');
      await tester.tap(find.byKey(const Key('emptyPlansTemplates')));
      await tester.pumpAndSettle();
      expect(find.byType(PlanTemplatesPage), findsOneWidget);

      await tester.tap(find.byKey(const Key('templateDetails_full_body')));
      await tester.pumpAndSettle();
      expect(find.text('Ganzkörper A'), findsOneWidget);
      expect(find.text('Kniebeuge'), findsOneWidget);
      expect(find.text('Bankdrücken'), findsOneWidget);

      await tester.tap(find.byTooltip('Zurück'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('planTemplates')), findsOneWidget);
    });

    testWidgets('the intro can be reopened from the settings', (tester) async {
      await pumpTestApp(tester, env);
      await tester.tap(find.byTooltip('Einstellungen'));
      await tester.pumpAndSettle();
      final tile = find.byKey(const Key('showWelcome'));
      await tester.scrollUntilVisible(
        tile,
        200,
        scrollable: find
            .descendant(
              of: find.byType(SettingsPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);
    });
  });
}
