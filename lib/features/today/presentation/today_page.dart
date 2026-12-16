import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/widgets/placeholder_page.dart';
import 'package:material_ui/material_ui.dart';

class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderPage(
      title: 'Heute',
      icon: Icons.today,
      phase: 7,
      child: FilledButton.icon(
        onPressed: () => context.push(AppRoutes.workout),
        icon: const Icon(Icons.play_arrow),
        label: const Text('Training starten'),
      ),
    );
  }
}
