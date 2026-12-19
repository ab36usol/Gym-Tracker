import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/plans/plan_logic.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/plans/application/plan_providers.dart';
import 'package:gym_tracker/features/plans/presentation/plan_target_sheet.dart';
import 'package:gym_tracker/features/plans/presentation/start_plan_day.dart';
import 'package:gym_tracker/features/workout/presentation/exercise_picker_sheet.dart';
import 'package:gym_tracker/widgets/async_detail_page.dart';
import 'package:gym_tracker/widgets/confirm_dialog.dart';
import 'package:gym_tracker/widgets/text_prompt_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Exercises of one training day: add, reorder (drag handle), edit targets,
/// remove (swipe) and start the workout.
class PlanDayPage extends ConsumerWidget {
  const PlanDayPage({required this.planId, required this.dayId, super.key});

  final int planId;
  final int dayId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(planDayProvider(dayId));
    return asyncDetailPage(
      day,
      notFound: 'Trainingstag nicht gefunden',
      builder: (d) => _DayScaffold(day: d),
    );
  }
}

class _DayScaffold extends ConsumerWidget {
  const _DayScaffold({required this.day});

  final PlanDay day;

  Future<void> _addExercise(BuildContext context, WidgetRef ref) async {
    final picked = await showExercisePicker(
      context,
      alreadyAdded: {for (final e in day.exercises) e.exerciseId},
    );
    if (picked == null) return;
    final rest =
        (await ref.read(settingsRepositoryProvider).get()).defaultRestSeconds;
    await ref
        .read(planRepositoryProvider)
        .addExercise(
          day.id,
          picked.id,
          restSeconds: rest,
          // Timed exercises have no reps.
          targetReps: picked.tracking.isTimed ? null : 10,
        );
  }

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final name = await showTextPrompt(
      context,
      title: 'Trainingstag umbenennen',
      label: 'Name',
      initialValue: day.name,
    );
    if (name != null) {
      await ref.read(planRepositoryProvider).renameDay(day.id, name);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: '„${day.name}“ löschen?',
      confirmLabel: 'Löschen',
    );
    if (!ok || !context.mounted) return;
    // Deleting removes this widget: take the router before.
    final router = GoRouter.of(context);
    await ref.read(planRepositoryProvider).deleteDay(day.id);
    router.go(AppRoutes.plan(day.planId));
  }

  Future<void> _editTargets(
    BuildContext context,
    WidgetRef ref,
    PlanExercise target,
    String name,
    ExerciseTracking tracking,
  ) async {
    final updated = await showPlanTargetSheet(
      context,
      target: target,
      exerciseName: name,
      tracking: tracking,
    );
    if (updated != null) {
      await ref.read(planRepositoryProvider).updateTargets(updated);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(planRepositoryProvider);
    final exercises = {
      for (final e
          in ref.watch(allExercisesProvider).value ?? const <Exercise>[])
        e.id: e,
    };
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(day.name),
        actions: [
          IconButton(
            tooltip: 'Umbenennen',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _rename(context, ref),
          ),
          PopupMenuButton<void>(
            tooltip: 'Weitere Optionen',
            itemBuilder: (context) => [
              PopupMenuItem(
                onTap: () => unawaited(_delete(context, ref)),
                child: const Text('Trainingstag löschen'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // All shell tabs live in one route: the default shared hero tag would
        // clash ("multiple heroes that share the same tag").
        heroTag: null,
        key: const Key('addPlanExercise'),
        onPressed: () => _addExercise(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Übung'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('startThisDay'),
                onPressed: day.exercises.isEmpty
                    ? null
                    : () => startPlanDayWorkout(context, ref, day.id),
                icon: const Icon(Icons.play_arrow),
                label: Text('${day.name} jetzt trainieren'),
              ),
            ),
          ),
          Expanded(
            child: day.exercises.isEmpty
                ? const Center(child: Text('Noch keine Übungen'))
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
                    itemCount: day.exercises.length,
                    onReorderItem: (oldIndex, newIndex) => unawaited(
                      repo.reorderExercises(
                        reorderList(
                          day.exercises.map((e) => e.id).toList(),
                          oldIndex,
                          newIndex,
                        ),
                      ),
                    ),
                    itemBuilder: (context, i) {
                      final t = day.exercises[i];
                      final exercise = exercises[t.exerciseId];
                      final name = exercise?.name ?? '…';
                      final tracking =
                          exercise?.tracking ?? ExerciseTracking.weightReps;
                      return Dismissible(
                        key: ValueKey(t.id),
                        direction: DismissDirection.endToStart,
                        background: ColoredBox(
                          color: scheme.errorContainer,
                          child: const Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: EdgeInsets.only(right: 16),
                              child: Icon(Icons.delete_outline),
                            ),
                          ),
                        ),
                        onDismissed: (_) =>
                            unawaited(repo.removeExercise(t.id)),
                        child: Card(
                          child: ListTile(
                            key: Key('planExercise_${t.exerciseId}'),
                            leading: ReorderableDragStartListener(
                              index: i,
                              child: const Icon(Icons.drag_handle),
                            ),
                            title: Text(name),
                            subtitle: Text(
                              describeTarget(
                                t,
                                formatWeight: formatWeight,
                                tracking: tracking,
                              ),
                            ),
                            trailing: const Icon(Icons.tune),
                            onTap: () =>
                                _editTargets(context, ref, t, name, tracking),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
