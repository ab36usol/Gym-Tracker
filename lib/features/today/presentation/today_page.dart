import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/constants/layout.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calculations/muscle_heatmap.dart';
import 'package:gym_tracker/domain/calendar/calendar_logic.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/goals/weekly_goals.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/recovery/recovery.dart';
import 'package:gym_tracker/domain/reminders/training_reminders.dart';
import 'package:gym_tracker/domain/today/today_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:gym_tracker/features/calendar/presentation/start_scheduled.dart';
import 'package:gym_tracker/features/today/application/today_providers.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_colors.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_intensity_legend.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Start page: today's muscle heatmap, planned trainings, start/resume
/// button and a summary of today's workouts.
class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final running = ref.watch(runningSessionProvider).value;
    final sessions =
        ref.watch(todaySessionsProvider).value ?? const <SessionOverview>[];
    final scheduled =
        ref.watch(todayScheduledProvider).value ?? const <ScheduledWorkout>[];
    final goals = ref.watch(weeklyGoalsProvider);

    final actions = <Widget>[
      _StartCard(running: running),
      if (scheduled.isNotEmpty) ...[
        const SizedBox(height: 16),
        const _SectionTitle('Heute geplant'),
        for (final w in scheduled)
          _PlannedTile(
            workout: w,
            done: isScheduledDone(w, [for (final o in sessions) o.session]),
            canStart: running == null,
          ),
      ],
      if (sessions.isNotEmpty) ...[
        const SizedBox(height: 16),
        const _SectionTitle('Heute absolviert'),
        _DaySummaryCard(sessions: sessions),
      ],
      if (goals.hasAnyGoal) ...[
        const SizedBox(height: 16),
        _WeeklyGoalCard(goals: goals, today: today),
      ],
    ];
    const heatmap = _HeatmapCard();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Heute'),
        actions: [
          IconButton(
            key: const Key('openSettings'),
            tooltip: 'Einstellungen',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => unawaited(context.push(AppRoutes.settings)),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final header = Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              DateFormat('EEEE, d. MMMM y', 'de_DE').format(today),
              key: const Key('todayDate'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          );
          if (constraints.maxWidth >= Breakpoints.expanded) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  flex: 3,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(16),
                    child: heatmap,
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  flex: 2,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [header, ...actions],
                  ),
                ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [header, ...actions, const SizedBox(height: 16), heatmap],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// "Training starten" or – while a workout is running – its elapsed time and
/// "Training fortsetzen".
class _StartCard extends ConsumerWidget {
  const _StartCard({required this.running});

  final WorkoutSession? running;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    await ref.read(workoutActionsProvider).startOrResume();
    if (context.mounted) await context.push(AppRoutes.workout);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final session = running;
    if (session == null) {
      return FilledButton.icon(
        key: const Key('startWorkout'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: () => unawaited(_open(context, ref)),
        icon: const Icon(Icons.play_arrow),
        label: const Text('Training starten'),
      );
    }
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.timer_outlined, color: scheme.onPrimaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Training läuft',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(color: scheme.onPrimaryContainer),
                  ),
                ),
                _Elapsed(since: session.startedAt),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('startWorkout'),
              onPressed: () => unawaited(_open(context, ref)),
              icon: const Icon(Icons.restore),
              label: const Text('Training fortsetzen'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ticking elapsed time (rebuilds only itself every second).
class _Elapsed extends ConsumerWidget {
  const _Elapsed({required this.since});

  final DateTime since;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now =
        ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now();
    return Text(
      formatDuration(now.difference(since)),
      key: const Key('todayElapsed'),
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
        color: Theme.of(context).colorScheme.onPrimaryContainer,
      ),
    );
  }
}

class _PlannedTile extends ConsumerWidget {
  const _PlannedTile({
    required this.workout,
    required this.done,
    required this.canStart,
  });

  final ScheduledWorkout workout;
  final bool done;
  final bool canStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final time = workout.timeOfDayMinutes;
    final title = scheduledTitle(workout);
    final details = [
      if (time != null) '${formatTimeOfDay(time)} Uhr' else 'ohne Uhrzeit',
      if (done) 'erledigt',
      ?workout.note,
    ];
    return Card(
      key: Key('todayPlanned_${workout.id}'),
      child: ListTile(
        leading: Icon(
          done ? Icons.event_available : Icons.event,
          color: done ? scheme.primary : null,
        ),
        title: Text(title),
        subtitle: Text(details.join(' · ')),
        trailing: done || !canStart
            ? null
            : FilledButton.tonal(
                key: Key('startScheduled_${workout.id}'),
                onPressed: () =>
                    unawaited(startScheduledWorkout(context, ref, workout)),
                child: const Text('Starten'),
              ),
      ),
    );
  }
}

/// Totals of today's workouts and a link to each of them.
class _DaySummaryCard extends ConsumerWidget {
  const _DaySummaryCard({required this.sessions});

  final List<SessionOverview> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final hasRunning = sessions.any((o) => !o.session.isFinished);
    // Tick only while a workout is running.
    final now = hasRunning
        ? (ref.watch(clockTickProvider).value ?? ref.watch(clockProvider).now())
        : ref.read(clockProvider).now();
    final summary = summarizeDay(sessions, now: now);
    // "Training teilen" shares the most recently finished training.
    final latestFinished = sessions
        .where((o) => o.session.isFinished)
        .fold<SessionOverview?>(
          null,
          (latest, o) =>
              latest == null ||
                  o.session.startedAt.isAfter(latest.session.startedAt)
              ? o
              : latest,
        );
    final exercises = ref.watch(todayTrainedMusclesProvider).value?.length ?? 0;

    Widget stat(String key, String value, String label) => Expanded(
      child: Column(
        children: [
          // Large values (volume) shrink instead of being cut off.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              key: Key(key),
              style: theme.textTheme.titleLarge,
              maxLines: 1,
            ),
          ),
          Text(label, style: theme.textTheme.labelSmall),
        ],
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
        child: Column(
          children: [
            Row(
              children: [
                stat(
                  'summaryDuration',
                  formatDuration(summary.duration),
                  'Dauer',
                ),
                stat('summarySets', '${summary.workingSets}', 'Sätze'),
                stat(
                  'summaryVolume',
                  formatVolume(summary.volume.roundToDouble()),
                  'Volumen',
                ),
                stat('summaryExercises', '$exercises', 'Übungen'),
              ],
            ),
            const Divider(height: 24),
            for (final o in sessions)
              ListTile(
                dense: true,
                leading: Icon(
                  o.session.isFinished
                      ? Icons.check_circle
                      : Icons.timer_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text(o.planDayName ?? 'Freies Training'),
                subtitle: Text(
                  o.session.isFinished
                      ? '${formatClock(o.session.startedAt)}–'
                            '${formatClock(o.session.endedAt!)} Uhr · '
                            '${formatSetCount(o.workingSets)}'
                      : 'seit ${formatClock(o.session.startedAt)} Uhr · läuft',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => o.session.isFinished
                    ? context.go(AppRoutes.session(o.session.id))
                    : unawaited(context.push(AppRoutes.workout)),
              ),
            if (latestFinished != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    key: const Key('shareToday'),
                    onPressed: () => unawaited(
                      context.push(
                        AppRoutes.shareSession(latestFinished.session.id),
                      ),
                    ),
                    icon: const Icon(Icons.share),
                    label: const Text('Training teilen'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Full-body muscle map: today's training or the recovery estimate.
class _HeatmapCard extends ConsumerWidget {
  const _HeatmapCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trained =
        ref.watch(todayTrainedMusclesProvider).value ??
        const <int, Map<MuscleId, MuscleRole>>{};
    final recovery = ref.watch(recoveryProvider);
    final mode =
        ref.watch(todayMapSelectionProvider) ??
        (trained.isEmpty && recovery.isNotEmpty
            ? TodayMapMode.recovery
            : TodayMapMode.today);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SegmentedButton<TodayMapMode>(
              key: const Key('todayMapMode'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: TodayMapMode.today,
                  label: Text('Heute trainiert'),
                  icon: Icon(Icons.local_fire_department_outlined),
                ),
                ButtonSegment(
                  value: TodayMapMode.recovery,
                  label: Text('Erholung'),
                  icon: Icon(Icons.battery_charging_full),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (s) =>
                  ref.read(todayMapSelectionProvider.notifier).select(s.single),
            ),
            const SizedBox(height: 12),
            if (mode == TodayMapMode.today)
              _TrainedToday(trained: trained)
            else
              _RecoveryView(recovery: recovery),
          ],
        ),
      ),
    );
  }
}

class _TrainedToday extends ConsumerWidget {
  const _TrainedToday({required this.trained});

  final Map<int, Map<MuscleId, MuscleRole>> trained;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final saturation =
        ref.watch(preferencesProvider).value?.heatmapSaturationPoints ??
        kDefaultHeatmapSaturationPoints;
    final intensities = muscleHeatmapIntensity(
      trained,
      saturationPoints: saturation,
    );
    final ranking = rankMuscleLoad(muscleLoadPoints(trained));
    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: MuscleMap(
            key: const Key('todayMuscleMap'),
            intensities: intensities,
          ),
        ),
        const SizedBox(height: 8),
        MuscleIntensityLegend(saturationPoints: saturation),
        const SizedBox(height: 12),
        if (ranking.isEmpty)
          Text(
            'Noch nichts trainiert. Hake Sätze ab, dann färben sich die '
            'beanspruchten Muskeln rot – je mehr Übungen, desto kräftiger.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              for (final r in ranking)
                Chip(
                  key: Key('trainedMuscle_${r.muscle.name}'),
                  avatar: CircleAvatar(
                    backgroundColor: muscleIntensityColor(
                      intensities[r.muscle] ?? 0,
                    ),
                  ),
                  label: Text(r.muscle.label),
                ),
            ],
          ),
      ],
    );
  }
}

/// Recovery estimate: map coloured by remaining fatigue + status per
/// muscle group.
class _RecoveryView extends ConsumerWidget {
  const _RecoveryView({required this.recovery});

  final List<MuscleRecovery> recovery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(quarterHourProvider);
    final groups = groupRecovery(recovery);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: MuscleMap(
            key: const Key('recoveryMuscleMap'),
            intensities: {for (final r in recovery) r.muscle: r.fatigue},
          ),
        ),
        const SizedBox(height: 8),
        const _RecoveryLegend(),
        const SizedBox(height: 12),
        if (recovery.isEmpty)
          Text(
            'Keine Belastung in den letzten Tagen – alle Muskeln sind erholt.',
            key: const Key('recoveryAllFresh'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          )
        else
          for (final g in groups)
            Padding(
              key: Key('recovery_${g.group}'),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: muscleIntensityColor(g.fatigue),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF8C8C8C)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(g.group, style: theme.textTheme.bodyLarge),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      switch ((g.state, g.readyAt)) {
                        (RecoveryState.recovered, _) => 'erholt',
                        (final state, final at?) =>
                          '${state.label} · bereit ${formatReadyAt(at, now)}',
                        (final state, null) => state.label,
                      },
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: g.state == RecoveryState.recovered
                            ? theme.colorScheme.primary
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 8),
        Text(
          'Grobe Schätzung aus deinen Sätzen: große Muskeln (Brust, Rücken, '
          'Beine) brauchen etwa $kRecoveryLargeMuscleHours h, kleine etwa '
          '$kRecoverySmallMuscleHours h.',
          textAlign: TextAlign.center,
          style: muted,
        ),
      ],
    );
  }
}

class _RecoveryLegend extends StatelessWidget {
  const _RecoveryLegend();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        children: [
          Container(
            height: 10,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: const Color(0xFF8C8C8C)),
              gradient: LinearGradient(
                colors: [
                  for (var i = 0; i <= 6; i++) muscleIntensityColor(i / 6),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text('erholt', style: style),
              const Spacer(),
              Text('ermüdet', style: style),
            ],
          ),
        ],
      ),
    );
  }
}

/// Progress towards the weekly goals (settings), with the days of the week.
class _WeeklyGoalCard extends ConsumerWidget {
  const _WeeklyGoalCard({required this.goals, required this.today});

  final WeeklyGoalProgress goals;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = goals.allReached;
    final onCard = done ? scheme.onTertiaryContainer : null;

    Widget bar(double value) => ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1).toDouble(),
        minHeight: 8,
      ),
    );

    return Card(
      key: const Key('weeklyGoalCard'),
      color: done ? scheme.tertiaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  done ? Icons.emoji_events : Icons.flag_outlined,
                  color: onCard,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    done ? 'Wochenziel geschafft!' : 'Wochenziel',
                    key: const Key('weeklyGoalTitle'),
                    style: theme.textTheme.titleMedium?.copyWith(color: onCard),
                  ),
                ),
                IconButton(
                  key: const Key('editWeeklyGoal'),
                  tooltip: 'Ziel ändern',
                  icon: Icon(Icons.tune, color: onCard),
                  onPressed: () => unawaited(context.push(AppRoutes.settings)),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WeekDays(trained: goals.trainedWeekdays, today: today),
                  if (goals.hasTrainingGoal) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Trainings',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: onCard,
                            ),
                          ),
                        ),
                        Text(
                          '${goals.trainings} / ${goals.trainingGoal}',
                          key: const Key('weeklyTrainings'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: onCard,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    bar(goals.trainings / goals.trainingGoal),
                  ],
                  if (goals.hasSetGoal) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Sätze pro Muskelgruppe '
                      '(${goals.groupsReached} von ${goals.groupSets.length})',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: onCard,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final MapEntry(key: group, value: sets)
                        in goals.groupSets.entries)
                      Padding(
                        key: Key('weeklySets_$group'),
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 88,
                              child: Text(
                                group,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: onCard,
                                ),
                              ),
                            ),
                            Expanded(child: bar(sets / goals.setGoal)),
                            SizedBox(
                              width: 64,
                              child: Text(
                                '${formatNumber(sets)} / ${goals.setGoal}',
                                textAlign: TextAlign.end,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: onCard,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mo … So, filled = trained that day, outlined = today.
class _WeekDays extends StatelessWidget {
  const _WeekDays({required this.trained, required this.today});

  final Set<int> trained;
  final DateTime today;

  static const _labels = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelSmall;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          Column(
            key: Key('weekDay_${i + 1}'),
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: trained.contains(i + 1) ? scheme.primary : null,
                  border: Border.all(
                    color: today.weekday == i + 1
                        ? scheme.primary
                        : scheme.outlineVariant,
                    width: today.weekday == i + 1 ? 2 : 1,
                  ),
                ),
                child: trained.contains(i + 1)
                    ? Icon(Icons.check, size: 16, color: scheme.onPrimary)
                    : null,
              ),
              const SizedBox(height: 2),
              Text(_labels[i], style: style),
            ],
          ),
      ],
    );
  }
}
