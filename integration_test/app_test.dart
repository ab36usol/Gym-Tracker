import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/main.dart' as app;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Smoke test for Phase 0. The full core-flow test (create exercise ->
  // workout -> heatmap -> progress) is added once those features exist.
  testWidgets('app starts on the "Heute" page', (tester) async {
    await app.main();
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Heute'), findsOneWidget);
  });
}
