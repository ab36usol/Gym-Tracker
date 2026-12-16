import 'package:gym_tracker/widgets/placeholder_page.dart';
import 'package:material_ui/material_ui.dart';

class PlansPage extends StatelessWidget {
  const PlansPage({super.key});

  @override
  Widget build(BuildContext context) => const PlaceholderPage(
    title: 'Trainingspläne',
    icon: Icons.list_alt,
    phase: 4,
  );
}
