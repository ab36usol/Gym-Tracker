import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/plans/plan_logic.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/plans/application/plan_providers.dart';
import 'package:gym_tracker/features/plans/presentation/start_plan_day.dart';
import 'package:gym_tracker/widgets/text_prompt_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// A plan with its training days (reorderable via drag handle).
class PlanDetailPage extends ConsumerWidget {
  const PlanDetailPage({required this.planId, super.key});

  final int planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider(planId));
    return switch (plan) {
      AsyncData(value: final p?) => _PlanScaffold(plan: p),
      AsyncData() => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Plan nicht gefunden')),
      ),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Fehler: $error')),
      ),
      _ => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _PlanScaffold extends ConsumerWidget {
  const _PlanScaffold({required this.plan});

  final WorkoutPlan plan;

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final name = await showTextPrompt(
      context,
      title: 'Plan umbenennen',
      label: 'Name',
      initialValue: plan.name,
    );
    if (name == null) return;
    await ref
        .read(planRepositoryProvider)
        .updatePlan(plan.id, name: name, note: plan.note);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('„${plan.name}“ löschen?'),
        content: const Text(
          'Der Plan mit allen Trainingstagen wird gelöscht. '
          'Bereits absolvierte Trainings bleiben erhalten.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(planRepositoryProvider).deletePlan(plan.id);
    if (context.mounted) context.go(AppRoutes.plans);
  }

  Future<void> _addDay(BuildContext context, WidgetRef ref) async {
    final name = await showTextPrompt(
      context,
      title: 'Neuer Trainingstag',
      label: 'Name, z. B. „Push“',
      confirmLabel: 'Hinzufügen',
    );
    if (name == null) return;
    await ref.read(planRepositoryProvider).addDay(plan.id, name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(planRepositoryProvider);
    final names = {
      for (final e
          in ref.watch(allExercisesProvider).value ?? const <Exercise>[])
        e.id: e.name,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(plan.name),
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
                child: const Text('Plan löschen'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // All shell tabs live in one route: the default shared hero tag would
        // clash ("multiple heroes that share the same tag").
        heroTag: null,
        key: const Key('addDay'),
        onPressed: () => _addDay(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Trainingstag'),
      ),
      body: plan.days.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Füge Trainingstage hinzu, z. B. „Push“, „Pull“ und „Beine“.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
              itemCount: plan.days.length,
              onReorderItem: (oldIndex, newIndex) => unawaited(
                repo.reorderDays(
                  reorderList(
                    plan.days.map((d) => d.id).toList(),
                    oldIndex,
                    newIndex,
                  ),
                ),
              ),
              itemBuilder: (context, i) {
                final day = plan.days[i];
                final preview = day.exercises
                    .map((e) => names[e.exerciseId] ?? '?')
                    .join(', ');
                return Card(
                  key: ValueKey(day.id),
                  child: ListTile(
                    leading: ReorderableDragStartListener(
                      index: i,
                      child: const Icon(Icons.drag_handle),
                    ),
                    title: Text(day.name),
                    subtitle: Text(
                      day.exercises.isEmpty
                          ? 'Noch keine Übungen'
                          : '${formatExerciseCount(day.exercises.length)} · $preview',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton.filledTonal(
                      key: Key('startDay_${day.id}'),
                      tooltip: 'Training starten',
                      icon: const Icon(Icons.play_arrow),
                      onPressed: day.exercises.isEmpty
                          ? null
                          : () => startPlanDayWorkout(context, ref, day.id),
                    ),
                    onTap: () => context.go(AppRoutes.planDay(plan.id, day.id)),
                  ),
                );
              },
            ),
    );
  }
}
