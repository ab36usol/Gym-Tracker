import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/features/plans/presentation/start_plan_day.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Starts a planned training: from its plan day if one is linked, otherwise
/// a free workout (or the running one is resumed).
Future<void> startScheduledWorkout(
  BuildContext context,
  WidgetRef ref,
  ScheduledWorkout workout,
) async {
  final dayId = workout.planDayId;
  if (dayId != null) {
    await startPlanDayWorkout(context, ref, dayId);
    return;
  }
  await ref.read(workoutActionsProvider).startOrResume();
  if (context.mounted) await context.push(AppRoutes.workout);
}
