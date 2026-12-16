import 'package:gym_tracker/widgets/placeholder_page.dart';
import 'package:material_ui/material_ui.dart';

class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) => const PlaceholderPage(
    title: 'Fortschritt',
    icon: Icons.show_chart,
    phase: 6,
  );
}
