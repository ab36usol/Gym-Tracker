import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calculations/strength.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/plans/application/plan_providers.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:gym_tracker/widgets/confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Read-only view of a performed workout: all exercises with their sets.
class SessionDetailPage extends ConsumerWidget {
  const SessionDetailPage({required this.sessionId, super.key});

  final int sessionId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Training löschen?',
      message: 'Alle Sätze dieses Trainings werden endgültig gelöscht.',
      confirmLabel: 'Löschen',
      confirmKey: const Key('confirmDeleteSession'),
    );
    if (!ok) return;
    await ref.read(workoutRepositoryProvider).deleteSession(sessionId);
    if (context.mounted) context.go(AppRoutes.calendar);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(sessionDetailsProvider(sessionId));
    return Scaffold(
      appBar: AppBar(
        title: Text(
          details.value == null
              ? 'Training'
              : formatDate(details.value!.session.date),
        ),
        actions: [
          if (details.value?.session.isFinished ?? false)
            IconButton(
              key: const Key('shareSession'),
              tooltip: 'Training teilen',
              icon: const Icon(Icons.share),
              onPressed: () =>
                  unawaited(context.push(AppRoutes.shareSession(sessionId))),
            ),
          if (details.value != null)
            PopupMenuButton<void>(
              key: const Key('sessionMenu'),
              tooltip: 'Weitere Optionen',
              itemBuilder: (context) => [
                PopupMenuItem(
                  onTap: () => unawaited(_delete(context, ref)),
                  child: const Text('Training löschen'),
                ),
              ],
            ),
        ],
      ),
      body: switch (details) {
        AsyncData(value: final d?) => _SessionBody(details: d),
        AsyncData() => const Center(child: Text('Training nicht gefunden')),
        AsyncError(:final error) => Center(child: Text('Fehler: $error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _SessionBody extends ConsumerWidget {
  const _SessionBody({required this.details});

  final WorkoutSessionDetails details;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = details.session;
    final planDayId = session.planDayId;
    final planDayName = planDayId == null
        ? null
        : ref.watch(planDayProvider(planDayId)).value?.name;
    final exercises = {
      for (final e
          in ref.watch(allExercisesProvider).value ?? const <Exercise>[])
        e.id: e,
    };
    final groups = groupSetsByExercise(details.sets);
    final totals = sessionTotals(details.sets);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
      itemCount: groups.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return _SummaryCard(
            session: session,
            planDayName: planDayName,
            totals: totals,
          );
        }
        final g = groups[i - 1];
        return _ExerciseSetsCard(
          name: exercises[g.exerciseId]?.name ?? 'Übung #${g.exerciseId}',
          group: g,
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.session,
    required this.planDayName,
    required this.totals,
  });

  final WorkoutSession session;
  final String? planDayName;
  final SessionTotals totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final end = session.endedAt;
    Widget row(IconData icon, String text, {Key? key}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, key: key)),
        ],
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              planDayName ?? 'Freies Training',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            row(
              Icons.schedule,
              end == null
                  ? 'seit ${formatClock(session.startedAt)} Uhr (läuft noch)'
                  : '${formatClock(session.startedAt)}–${formatClock(end)} Uhr'
                        ' · Dauer ${formatDuration(end.difference(session.startedAt))}',
              key: const Key('sessionTime'),
            ),
            row(
              Icons.fitness_center,
              '${formatExerciseCount(totals.exercises)} · '
              '${formatSetCount(totals.completedSets)}',
            ),
            row(
              Icons.bar_chart,
              'Volumen ${formatVolume(totals.volume)}',
              key: const Key('sessionVolume'),
            ),
            if (session.note case final note?) row(Icons.notes, note),
            if (end == null) ...[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: () => unawaited(context.push(AppRoutes.workout)),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Zum laufenden Training'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExerciseSetsCard extends StatelessWidget {
  const _ExerciseSetsCard({required this.name, required this.group});

  final String name;
  final SessionExerciseGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final working = group.sets.where((s) => s.isWorkingSet).toList();
    final volume = totalVolume([
      for (final s in working) (reps: s.reps, weight: s.weight),
    ]);
    final timed = working.any((s) => s.durationSeconds != null);
    final seconds = working.fold(0, (sum, s) => sum + (s.durationSeconds ?? 0));
    final meters = working.fold(0, (sum, s) => sum + (s.distanceMeters ?? 0));
    var n = 0;

    return Card(
      key: Key('sessionExercise_${group.exerciseId}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            for (final s in group.sets)
              if (s.isCompleted)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 32,
                        child: Text(
                          s.isWarmup ? 'A' : '${++n}',
                          style: s.isWarmup
                              ? muted
                              : theme.textTheme.labelLarge,
                        ),
                      ),
                      Text(
                        formatSetEntry(s),
                        style: s.isWarmup ? muted : theme.textTheme.bodyLarge,
                      ),
                      if (s.rpe case final rpe?)
                        Text('  RPE ${formatNumber(rpe)}', style: muted),
                      if (s.isWarmup) Text('  Aufwärmen', style: muted),
                    ],
                  ),
                ),
            if (working.isNotEmpty) ...[
              const Divider(height: 16),
              Text(
                timed
                    ? '${formatSetCount(working.length)} · '
                          '${formatSetDuration(seconds)}'
                          '${meters > 0 ? ' · ${formatDistance(meters)}' : ''}'
                    : '${formatSetCount(working.length)} · '
                          '${formatVolume(volume)} Volumen',
                style: muted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
