import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/achievements/achievements.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/exercise_aliases.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:gym_tracker/features/achievements/presentation/new_badges_list.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/plans/application/plan_providers.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:gym_tracker/features/workout/presentation/exercise_picker_sheet.dart';
import 'package:gym_tracker/features/workout/presentation/record_celebration.dart';
import 'package:gym_tracker/features/workout/presentation/rest_timer_bar.dart';
import 'package:gym_tracker/features/workout/presentation/training_advice_list.dart';
import 'package:gym_tracker/features/workout/presentation/training_aid_sheets.dart';
import 'package:gym_tracker/features/workout/presentation/workout_exercise_card.dart';
import 'package:gym_tracker/widgets/confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Active workout session (full-screen, outside the navigation shell).
class WorkoutPage extends ConsumerWidget {
  const WorkoutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(runningSessionProvider);
    return switch (running) {
      AsyncData(value: final session?) => _ActiveWorkout(session: session),
      AsyncData() => const _NoWorkout(),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(title: const Text('Training')),
        body: Center(child: Text('Fehler: $error')),
      ),
      _ => Scaffold(
        appBar: AppBar(title: const Text('Training')),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _NoWorkout extends ConsumerWidget {
  const _NoWorkout();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Training')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.timer_outlined,
                size: 64,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'Kein laufendes Training',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () =>
                    unawaited(ref.read(workoutActionsProvider).startOrResume()),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Leeres Training starten'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveWorkout extends ConsumerWidget {
  const _ActiveWorkout({required this.session});

  final WorkoutSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(sessionDetailsProvider(session.id));
    final exercises = ref.watch(allExercisesProvider).value ?? const [];
    final byId = {for (final e in exercises) e.id: e};
    final sets = details.value?.sets ?? const <SetEntry>[];
    final groups = groupSetsByExercise(sets);
    final planDayId = session.planDayId;
    final planDay = planDayId == null
        ? null
        : ref.watch(planDayProvider(planDayId)).value;
    final targets = <int, PlanExercise>{
      for (final t in planDay?.exercises ?? const <PlanExercise>[])
        t.exerciseId: t,
    };

    Future<void> addExercise() async {
      final picked = await showExercisePicker(
        context,
        alreadyAdded: {for (final g in groups) g.exerciseId},
      );
      if (picked == null) return;
      await ref
          .read(workoutActionsProvider)
          .addExercise(session.id, picked.id, groups);
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              planDay == null ? 'Training' : 'Training – ${planDay.name}',
              key: const Key('workoutTitle'),
            ),
            _ElapsedTime(startedAt: session.startedAt),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: FilledButton(
              key: const Key('finishWorkout'),
              onPressed: () =>
                  unawaited(_finish(context, ref, sets, byId, targets)),
              child: const Text('Beenden'),
            ),
          ),
          PopupMenuButton<void>(
            tooltip: 'Weitere Optionen',
            key: const Key('workoutMenu'),
            itemBuilder: (context) => [
              PopupMenuItem(
                key: const Key('editSessionNote'),
                onTap: () => unawaited(_editNote(context, ref)),
                child: Text(
                  session.note == null
                      ? 'Notiz hinzufügen'
                      : 'Notiz bearbeiten',
                ),
              ),
              PopupMenuItem(
                onTap: () => unawaited(_discard(context, ref)),
                child: const Text('Training verwerfen'),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: const RestTimerBar(),
      body: details.isLoading && details.value == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                Positioned.fill(
                  child: _list(
                    context,
                    ref,
                    groups,
                    byId,
                    targets,
                    addExercise,
                  ),
                ),
                Positioned.fill(
                  child: RecordCelebrationOverlay(
                    exerciseNames: {for (final e in exercises) e.id: e.name},
                  ),
                ),
              ],
            ),
    );
  }

  Widget _list(
    BuildContext context,
    WidgetRef ref,
    List<SessionExerciseGroup> groups,
    Map<int, Exercise> byId,
    Map<int, PlanExercise> targets,
    Future<void> Function() addExercise,
  ) => ListView.builder(
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
    itemCount: groups.length + 2,
    itemBuilder: (context, index) {
      // Item 0: the training note (if any).
      if (index == 0) {
        final note = session.note;
        if (note == null) return const SizedBox.shrink();
        return Card(
          key: const Key('sessionNote'),
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: ListTile(
            leading: const Icon(Icons.notes),
            title: Text(note),
            onTap: () => unawaited(_editNote(context, ref)),
          ),
        );
      }
      final i = index - 1;
      if (i == groups.length) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (groups.isEmpty) ...[
                Text(
                  'Füge deine erste Übung hinzu.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
              ],
              FilledButton.tonalIcon(
                key: const Key('addExercise'),
                onPressed: () => unawaited(addExercise()),
                icon: const Icon(Icons.add),
                label: const Text('Übung hinzufügen'),
              ),
            ],
          ),
        );
      }
      final group = groups[i];
      final opposite = _oppositeOf(ref, group, groups, byId);
      return WorkoutExerciseCard(
        key: ValueKey(group.exerciseId),
        sessionId: session.id,
        group: group,
        exercise: byId[group.exerciseId],
        target: targets[group.exerciseId],
        opposite: opposite,
        onAddOpposite: opposite == null
            ? null
            : () => unawaited(
                ref
                    .read(workoutActionsProvider)
                    .addExercise(session.id, opposite.id, groups, after: group),
              ),
      );
    },
  );

  /// Second direction of the machine, unless switched off, archived or
  /// already part of the training.
  Exercise? _oppositeOf(
    WidgetRef ref,
    SessionExerciseGroup group,
    List<SessionExerciseGroup> groups,
    Map<int, Exercise> byId,
  ) {
    final prefs = ref.watch(preferencesProvider).value;
    if (!(prefs?.oppositeExercise ?? true)) return null;
    final key = oppositeSeedKey(byId[group.exerciseId]?.seedKey);
    if (key == null) return null;
    final other = byId.values.where((e) => e.seedKey == key).firstOrNull;
    if (other == null ||
        other.isArchived ||
        groups.any((g) => g.exerciseId == other.id)) {
      return null;
    }
    return other;
  }

  Future<void> _finish(
    BuildContext context,
    WidgetRef ref,
    List<SetEntry> sets,
    Map<int, Exercise> exercises,
    Map<int, PlanExercise> targets,
  ) async {
    final totals = sessionTotals(sets);
    final duration = session.durationAt(ref.read(clockProvider).now());
    final hasCompleted = sets.any((s) => s.isCompleted);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Training beenden?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dauer: ${formatDuration(duration)}'),
            Text('Übungen: ${totals.exercises}'),
            Text('Abgehakte Sätze: ${totals.completedSets}'),
            Text('Volumen: ${formatVolume(totals.volume)}'),
            if (totals.openSets > 0) ...[
              const SizedBox(height: 12),
              Text(
                totals.openSets == 1
                    ? '1 nicht abgehakter Satz wird verworfen.'
                    : '${totals.openSets} nicht abgehakte Sätze werden '
                          'verworfen.',
              ),
            ],
            if (!hasCompleted) ...[
              const SizedBox(height: 12),
              const Text(
                'Ohne abgehakte Sätze wird das Training nicht gespeichert.',
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Weiter trainieren'),
          ),
          FilledButton(
            key: const Key('confirmFinish'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Beenden'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    // Finishing rebuilds this page ("Kein laufendes Training") and unmounts
    // this widget at any moment: take everything needed afterwards now and
    // never use context or ref below.
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final clock = ref.read(clockProvider);
    final achievements = ref.read(achievementRepositoryProvider);
    final actions = ref.read(workoutActionsProvider);
    final prefs = await ref.read(settingsRepositoryProvider).get();
    final advice = <ExerciseAdvice>[
      if (prefs.setEffort && prefs.trainingAdvice)
        for (final a in await actions.adviceFor(
          sets,
          exercises: exercises,
          targetReps: {
            for (final t in targets.values) t.exerciseId: t.targetReps,
          },
        ))
          (name: exercises[a.exerciseId]!.name, suggestion: a.suggestion),
    ];
    await actions.finish(session.id, hasCompletedSets: hasCompleted);
    if (!hasCompleted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Training verworfen')),
      );
      router.go(AppRoutes.today);
      return;
    }
    // Badges reached with this training (unlock time = its start).
    final newBadges = unlocksAt(
      evaluateAchievements(await achievements.load(clock.now())),
      session.startedAt,
    );
    // This page switches to "Kein laufendes Training" once the session is
    // finished: show the dialog on "Heute" (root navigator) instead.
    router.go(AppRoutes.today);
    await WidgetsBinding.instance.endOfFrame;
    final rootContext = router.routerDelegate.navigatorKey.currentContext;
    if (rootContext == null || !rootContext.mounted) return;
    final share = await showDialog<bool>(
      context: rootContext,
      builder: (context) => AlertDialog(
        key: const Key('workoutDoneDialog'),
        icon: const Icon(Icons.emoji_events_outlined, size: 36),
        title: const Text('Training gespeichert 💪'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${formatDuration(duration)} · '
                '${formatSetCount(totals.completedSets)} · '
                '${formatVolume(totals.volume)}',
              ),
              if (newBadges.isNotEmpty) ...[
                const SizedBox(height: 16),
                NewBadgesList(unlocks: newBadges),
              ],
              if (advice.isNotEmpty) ...[
                const SizedBox(height: 16),
                TrainingAdviceList(advice: advice),
              ],
              const SizedBox(height: 16),
              const Text('Möchtest du dein Training als Bild teilen?'),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('workoutDoneClose'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Fertig'),
          ),
          FilledButton.icon(
            key: const Key('workoutDoneShare'),
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.share),
            label: const Text('Teilen'),
          ),
        ],
      ),
    );
    if (share ?? false) {
      unawaited(router.push(AppRoutes.shareSession(session.id)));
    }
  }

  Future<void> _editNote(BuildContext context, WidgetRef ref) async {
    final note = await showSessionNoteDialog(context, current: session.note);
    if (note == null) return;
    await ref.read(workoutActionsProvider).setSessionNote(session.id, note);
  }

  Future<void> _discard(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Training verwerfen?',
      message: 'Alle Sätze dieses Trainings werden gelöscht.',
      confirmLabel: 'Verwerfen',
    );
    if (!confirmed || !context.mounted) return;
    // Deleting removes this widget: take the router before.
    final router = GoRouter.of(context);
    await ref.read(workoutActionsProvider).discard(session.id);
    router.go(AppRoutes.today);
  }
}

/// "Seit 0:42:17" – rebuilds once per second, only this text.
class _ElapsedTime extends ConsumerWidget {
  const _ElapsedTime({required this.startedAt});

  final DateTime startedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockTickProvider).value ?? startedAt;
    return Text(
      formatDuration(now.difference(startedAt)),
      key: const Key('elapsedTime'),
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}
