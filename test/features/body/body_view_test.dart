import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/repositories/body_repository.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/features/body/presentation/body_view.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  late TestEnv env;

  tearDown(() => env.dispose());

  Future<void> openBodyView(WidgetTester tester) async {
    await pumpTestApp(tester, env, size: const Size(400, 1000));
    await tapTab(tester, 'Fortschritt');
    await tester.tap(find.byKey(const Key('progressView_body')));
    await tester.pumpAndSettle();
  }

  /// The sheet loads the stored values of the day (real async DB work).
  Future<void> settleDb(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<List<BodyEntry>> stored(WidgetTester tester) async => (await tester
      .runAsync(() => BodyRepository(env.db).watchEntries().first))!;

  /// The sheet can be taller than the screen (circumferences open).
  Future<void> tapInSheet(WidgetTester tester, String key) async {
    // A focused text field keeps scrolling itself back into view.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await settleDb(tester);
  }

  /// Scrolls the body view back to the top card.
  Future<void> scrollToLatest(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.byKey(const Key('bodyLatest')),
      -300,
      scrollable: find
          .descendant(
            of: find.byType(BodyView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  String text(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  group('no data yet', () {
    setUp(() async => env = await createTestEnv());

    testWidgets('first measurement via the sheet', (tester) async {
      await openBodyView(tester);
      expect(find.text('Noch keine Körpermaße'), findsOneWidget);

      await tester.tap(find.byKey(const Key('addMeasurement')));
      await settleDb(tester);
      expect(find.text('Mi., 16.12.2026'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('bodyField_weight')), '82,4');
      await tester.enterText(find.byKey(const Key('bodyField_bodyFat')), '18');
      await tapInSheet(tester, 'saveMeasurement');

      expect(text(tester, 'bodyLatest'), '82,4 kg');
      expect(text(tester, 'bodyChange'), 'am 16.12.2026');
      expect(find.byKey(const Key('bodyMetric_bodyFat')), findsOneWidget);
      expect(find.text('82,4 kg · Körperfett 18 %'), findsOneWidget);
      expect(await stored(tester), hasLength(2));
    });

    testWidgets('implausible values are rejected', (tester) async {
      await openBodyView(tester);
      await tester.tap(find.byKey(const Key('addMeasurement')));
      await settleDb(tester);
      await tester.enterText(find.byKey(const Key('bodyField_weight')), '8');
      await tapInSheet(tester, 'saveMeasurement');
      expect(find.text('20–400 kg'), findsOneWidget);
      expect(find.byKey(const Key('saveMeasurement')), findsOneWidget);
      expect(await stored(tester), isEmpty);
    });
  });

  group('with history', () {
    setUp(() async {
      env = await createTestEnv();
      final repo = BodyRepository(env.db);
      // Weight over ~6 weeks, waist twice.
      const weights = {1: 85.0, 5: 84.6, 10: 84.0, 16: 83.5, 20: 83.1};
      for (final MapEntry(key: day, value: w) in weights.entries) {
        await repo.saveDay(DateTime(2026, 11, day), {BodyMetric.weight: w});
      }
      await repo.saveDay(DateTime(2026, 12, 16), const {
        BodyMetric.weight: 82.0,
        BodyMetric.waist: 86,
      });
      await repo.saveDay(DateTime(2026, 11, 10), const {BodyMetric.waist: 88});
    });

    testWidgets('latest value, change, chart and metric switch', (
      tester,
    ) async {
      await openBodyView(tester);
      expect(text(tester, 'bodyLatest'), '82 kg');
      // 30 days before 16.12. = 16.11. → entry of 16.11.: 83,5 kg.
      expect(text(tester, 'bodyChange'), '−1,5 kg seit 16.11.2026');
      expect(
        find.text('Punkte = Messungen, Linie = 7-Tage-Schnitt'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('bodyMetric_waist')));
      await tester.pumpAndSettle();
      expect(text(tester, 'bodyLatest'), '86 cm');
      expect(text(tester, 'bodyChange'), '−2 cm seit 10.11.2026');
      expect(find.text('Ein Punkt pro Messung'), findsOneWidget);
    });

    testWidgets('edit and delete a day from the history', (tester) async {
      await openBodyView(tester);
      final day = find.byKey(const Key('bodyDay_16.12.2026'));
      await tester.ensureVisible(day);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: day, matching: find.text('82 kg · Taille 86 cm')),
        findsOneWidget,
      );
      await tester.tap(day);
      await settleDb(tester);
      // Stored values are loaded, circumferences opened.
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('bodyField_weight')))
            .controller!
            .text,
        '82',
      );
      expect(find.byKey(const Key('bodyField_waist')), findsOneWidget);

      // Clearing a field deletes that value only.
      await tester.enterText(find.byKey(const Key('bodyField_waist')), '');
      await tester.enterText(find.byKey(const Key('bodyField_weight')), '81,8');
      await tapInSheet(tester, 'saveMeasurement');
      await scrollToLatest(tester);
      expect(text(tester, 'bodyLatest'), '81,8 kg');
      final afterEdit = await stored(tester);
      expect(afterEdit.where((e) => e.date == DateTime(2026, 12, 16)), [
        BodyEntry(
          date: DateTime(2026, 12, 16),
          metric: BodyMetric.weight,
          value: 81.8,
        ),
      ]);

      await tester.ensureVisible(day);
      await tester.pumpAndSettle();
      await tester.tap(day);
      await settleDb(tester);
      await tapInSheet(tester, 'deleteMeasurement');
      expect(find.byKey(const Key('bodyDay_16.12.2026')), findsNothing);
      await scrollToLatest(tester);
      expect(text(tester, 'bodyLatest'), '83,1 kg');
    });
  });
}
