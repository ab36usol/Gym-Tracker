import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:gym_tracker/widgets/placeholder_page.dart';
import 'package:material_ui/material_ui.dart';

class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(runningSessionProvider).value;

    Future<void> openWorkout() async {
      await ref.read(workoutActionsProvider).startOrResume();
      if (context.mounted) await context.push(AppRoutes.workout);
    }

    return PlaceholderPage(
      title: 'Heute',
      icon: Icons.today,
      phase: 7,
      child: FilledButton.icon(
        key: const Key('startWorkout'),
        onPressed: openWorkout,
        icon: Icon(running == null ? Icons.play_arrow : Icons.restore),
        label: Text(
          running == null ? 'Training starten' : 'Training fortsetzen',
        ),
      ),
    );
  }
}
