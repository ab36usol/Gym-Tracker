import 'package:gym_tracker/widgets/placeholder_page.dart';
import 'package:material_ui/material_ui.dart';

/// Active workout session (full-screen, outside the navigation shell).
class WorkoutPage extends StatelessWidget {
  const WorkoutPage({super.key});

  @override
  Widget build(BuildContext context) => const PlaceholderPage(
    title: 'Training',
    icon: Icons.timer,
    phase: 3,
  );
}
