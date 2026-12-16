import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await createTestEnv());
  tearDown(() => env.dispose());

  testWidgets('narrow window uses bottom navigation (phone layout)', (
    tester,
  ) async {
    await pumpTestApp(tester, env);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await unmountApp(tester);
  });

  testWidgets('wide window uses navigation rail', (tester) async {
    await pumpTestApp(tester, env, size: const Size(1280, 800));

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await unmountApp(tester);
  });

  testWidgets('starts on "Heute" and navigates to "Übungen"', (tester) async {
    await pumpTestApp(tester, env);

    expect(find.widgetWithText(AppBar, 'Heute'), findsOneWidget);

    await tapTab(tester, 'Übungen');

    expect(find.widgetWithText(AppBar, 'Übungen'), findsOneWidget);
    await unmountApp(tester);
  });

  testWidgets('"Training starten" opens the full-screen workout page', (
    tester,
  ) async {
    await pumpTestApp(tester, env);

    await tester.tap(find.text('Training starten'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Training'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await unmountApp(tester);
  });

  testWidgets('pushing a page after visiting all tabs works (no duplicate '
      'FAB hero tags across the kept-alive tabs)', (tester) async {
    await pumpTestApp(tester, env);
    for (final tab in ['Übungen', 'Pläne', 'Kalender', 'Fortschritt']) {
      await tapTab(tester, tab);
    }
    // Every tab's list page (with its FAB) is now alive; open the
    // full-screen workout on the root navigator.
    await tapTab(tester, 'Heute');
    await tester.tap(find.byKey(const Key('startWorkout')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('finishWorkout')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
