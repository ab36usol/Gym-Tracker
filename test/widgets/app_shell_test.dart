import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/app.dart';
import 'package:material_ui/material_ui.dart';

Future<void> pumpAppAtSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: GymTrackerApp()));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('narrow window uses bottom navigation (phone layout)', (
    tester,
  ) async {
    await pumpAppAtSize(tester, const Size(400, 850));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('wide window uses navigation rail', (tester) async {
    await pumpAppAtSize(tester, const Size(1280, 800));

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('starts on "Heute" and navigates to "Übungen"', (tester) async {
    await pumpAppAtSize(tester, const Size(400, 850));

    expect(find.widgetWithText(AppBar, 'Heute'), findsOneWidget);

    await tester.tap(find.text('Übungen'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Übungen'), findsOneWidget);
  });

  testWidgets('"Training starten" opens the full-screen workout page', (
    tester,
  ) async {
    await pumpAppAtSize(tester, const Size(400, 850));

    await tester.tap(find.text('Training starten'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Training'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
}
