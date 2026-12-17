import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:gym_tracker/widgets/confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Starts a workout for a plan day and opens it. If another workout is still
/// running, the user can resume that one instead.
Future<void> startPlanDayWorkout(
  BuildContext context,
  WidgetRef ref,
  int dayId,
) async {
  final running = await ref
      .read(workoutRepositoryProvider)
      .findRunningSession();
  if (!context.mounted) return;
  if (running != null) {
    final resume = await showConfirmDialog(
      context,
      title: 'Training läuft bereits',
      message:
          'Beende zuerst das laufende Training, bevor du ein neues startest.',
      confirmLabel: 'Zum laufenden Training',
    );
    if (resume && context.mounted) {
      await context.push(AppRoutes.workout);
    }
    return;
  }
  await ref.read(workoutActionsProvider).startFromPlanDay(dayId);
  if (context.mounted) await context.push(AppRoutes.workout);
}
