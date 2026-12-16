import 'package:gym_tracker/widgets/placeholder_page.dart';
import 'package:material_ui/material_ui.dart';

class ExercisesPage extends StatelessWidget {
  const ExercisesPage({super.key});

  @override
  Widget build(BuildContext context) => const PlaceholderPage(
    title: 'Übungen',
    icon: Icons.fitness_center,
    phase: 2,
  );
}
