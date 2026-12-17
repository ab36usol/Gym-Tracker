import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/stats/dashboard.dart';
import 'package:gym_tracker/domain/stats/enjoyer.dart';
import 'package:gym_tracker/features/achievements/presentation/achievements_card.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/progress/application/progress_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Weeks shown in the "Trainings pro Woche" chart.
const int kDashboardWeeks = 12;

/// Overview of all trainings: streak, totals, weekly frequency, sets per
/// muscle and most trained exercises.
class DashboardView extends ConsumerWidget {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(allSessionOverviewsProvider);
    return switch (all) {
      AsyncData(:final value) when value.isEmpty => const _EmptyDashboard(),
      AsyncData(:final value) => _DashboardContent(overviews: value),
      AsyncError(:final error) => Center(child: Text('Fehler: $error')),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _DashboardContent extends ConsumerWidget {
  const _DashboardContent({required this.overviews});

  final List<SessionOverview> overviews;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).now();
    final range = ref.watch(dashboardRangeProvider);
    final since = range.since(now);
    final inRange = [
      for (final o in overviews)
        if (since == null || !o.session.date.isBefore(since)) o,
    ];
    final finishedDays = [
      for (final o in overviews)
        if (o.session.endedAt != null) o.session.date,
    ];
    final totals = summarizeTrainings(inRange);
    final usage = ref.watch(exerciseUsageProvider(range)).value ?? const [];
    final exercises = {
      for (final e
          in ref.watch(allExercisesProvider).value ?? const <Exercise>[])
        e.id: e,
    };
    final muscles = setsPerMuscle(
      {for (final u in usage) u.exerciseId: u.workingSets},
      {for (final e in exercises.values) e.id: e.muscles},
    );
    final enjoyer = analyzeEnjoyer(
      sessions: totals.sessions,
      muscleSets: muscles,
      usage: usage,
      exerciseNames: {for (final e in exercises.values) e.id: e.name},
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        SegmentedButton<ProgressRange>(
          key: const Key('dashboardRange'),
          showSelectedIcon: false,
          segments: [
            for (final r in ProgressRange.values)
              ButtonSegment(
                value: r,
                label: Text(r.label, key: Key('dashboardRange_${r.name}')),
              ),
          ],
          selected: {range},
          onSelectionChanged: (s) =>
              ref.read(dashboardRangeProvider.notifier).select(s.single),
        ),
        const SizedBox(height: 12),
        _StreakCard(weeks: weekStreak(finishedDays, now)),
        const SizedBox(height: 12),
        _EnjoyerCard(analysis: enjoyer),
        const SizedBox(height: 12),
        const AchievementsCard(),
        const SizedBox(height: 12),
        _TotalsGrid(totals: totals),
        const SizedBox(height: 24),
        const _SectionTitle('Trainings pro Woche'),
        _WeeklyChart(
          weeks: sessionsPerWeek(
            finishedDays,
            now: now,
            weeks: kDashboardWeeks,
          ),
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Sätze pro Muskel'),
        Text(
          'Primärmuskel zählt 1 Satz, Nebenmuskel einen halben.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        if (muscles.isEmpty)
          const Text('Keine Sätze in diesem Zeitraum.')
        else
          _MuscleBars(muscles: muscles),
        const SizedBox(height: 24),
        const _SectionTitle('Häufigste Übungen'),
        if (usage.isEmpty)
          const Text('Keine Übungen in diesem Zeitraum.')
        else
          for (final u in topExercises(usage))
            ListTile(
              key: Key('topExercise_${u.exerciseId}'),
              contentPadding: EdgeInsets.zero,
              title: Text(exercises[u.exerciseId]?.name ?? '…'),
              subtitle: Text(
                '${formatCount(u.sessions, 'Training', 'Trainings')} · '
                '${formatSetCount(u.workingSets)}',
              ),
              trailing: const Icon(Icons.show_chart),
              onTap: () => ref
                  .read(progressSelectionProvider.notifier)
                  .selectExercise(u.exerciseId),
            ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.weeks});

  final int weeks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = weeks > 0;
    return Card(
      key: const Key('dashboardStreak'),
      color: active ? const Color(0xFFFFF3E0) : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              Icons.local_fire_department,
              size: 40,
              color: active
                  ? const Color(0xFFF57C00)
                  : theme.colorScheme.outline,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    active
                        ? '${formatCount(weeks, 'Woche', 'Wochen')} in Folge'
                        : 'Keine aktive Serie',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: active ? const Color(0xFF5D4037) : null,
                    ),
                  ),
                  Text(
                    active
                        ? 'Jede Woche mindestens ein Training.'
                        : 'Trainiere diese Woche, um eine Serie zu starten.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: active ? const Color(0xFF5D4037) : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnjoyerCard extends ConsumerWidget {
  const _EnjoyerCard({required this.analysis});

  final EnjoyerAnalysis analysis;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muscle = analysis.muscle;
    final exercise = analysis.exercise;
    return Card(
      key: const Key('enjoyerCard'),
      color: analysis.hasTitle ? scheme.tertiaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!analysis.hasTitle)
              ListTile(
                key: const Key('enjoyerPending'),
                leading: Icon(
                  Icons.emoji_events_outlined,
                  size: 32,
                  color: scheme.outline,
                ),
                title: const Text('Dein Enjoyer-Titel'),
                subtitle: Text(
                  analysis.missingSessions > 0
                      ? 'Noch '
                            '${formatCount(analysis.missingSessions, 'Training', 'Trainings')}'
                            ' in diesem Zeitraum, dann zeigen wir deinen '
                            'Lieblingsmuskel und deine Lieblingsübung.'
                      : 'Keine Sätze in diesem Zeitraum.',
                ),
              ),
            if (muscle != null)
              _EnjoyerTile(
                key: const Key('enjoyerMuscle'),
                icon: Icons.emoji_events,
                title: muscle.title,
                subtitle:
                    'Lieblingsmuskel · ${formatNumber(muscle.sets)} Sätze '
                    '(${(muscle.share * 100).round()} %)',
              ),
            if (exercise != null)
              _EnjoyerTile(
                key: const Key('enjoyerExercise'),
                icon: Icons.favorite,
                title: exercise.title,
                subtitle:
                    'Lieblingsübung · '
                    '${formatCount(exercise.sessions, 'Training', 'Trainings')}'
                    ' · ${formatSetCount(exercise.workingSets)}',
                onTap: exercise.exerciseIds.length == 1
                    ? () => ref
                          .read(progressSelectionProvider.notifier)
                          .selectExercise(exercise.exerciseIds.single)
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _EnjoyerTile extends StatelessWidget {
  const _EnjoyerTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onContainer = theme.colorScheme.onTertiaryContainer;
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, size: 32, color: theme.colorScheme.tertiary),
      title: Text(
        title,
        style: theme.textTheme.titleMedium?.copyWith(
          color: onContainer,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(color: onContainer),
      ),
      trailing: onTap == null
          ? null
          : Icon(Icons.show_chart, color: onContainer),
    );
  }
}

class _TotalsGrid extends StatelessWidget {
  const _TotalsGrid({required this.totals});

  final TrainingTotals totals;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      ('statSessions', 'Trainings', '${totals.sessions}', Icons.fitness_center),
      (
        'statDuration',
        'Trainingszeit',
        formatHoursMinutes(totals.totalDuration),
        Icons.timer_outlined,
      ),
      (
        'statAvgDuration',
        'Ø Dauer',
        formatHoursMinutes(totals.averageDuration),
        Icons.av_timer,
      ),
      ('statSets', 'Sätze', '${totals.workingSets}', Icons.repeat),
      (
        'statVolume',
        'Volumen',
        formatVolume(totals.volume),
        Icons.stacked_bar_chart,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? 3 : 2;
        final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (key, label, value, icon) in tiles)
              SizedBox(
                width: width,
                child: _StatTile(
                  key: Key(key),
                  label: label,
                  value: value,
                  icon: icon,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: theme.textTheme.titleLarge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({required this.weeks});

  final List<WeekCount> weeks;

  static const double _maxBarHeight = 96;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final max = weeks.fold(1, (m, w) => w.sessions > m ? w.sessions : m);
    return SizedBox(
      key: const Key('weeklyChart'),
      height: _maxBarHeight + 44,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, w) in weeks.indexed)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (w.sessions > 0)
                    Text('${w.sessions}', style: theme.textTheme.labelSmall),
                  const SizedBox(height: 2),
                  Container(
                    height: w.sessions == 0
                        ? 2
                        : _maxBarHeight * w.sessions / max,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == weeks.length - 1
                          ? theme.colorScheme.primary
                          : theme.colorScheme.primary.withValues(alpha: 0.45),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    // Every second label to keep phones readable.
                    (weeks.length - 1 - i).isEven
                        ? formatWeekOfYear(w.weekStart).substring(3)
                        : '',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MuscleBars extends StatelessWidget {
  const _MuscleBars({required this.muscles});

  final List<(MuscleId, double)> muscles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final max = muscles.first.$2;
    return Column(
      children: [
        for (final (muscle, sets) in muscles)
          Padding(
            key: Key('muscleSets_${muscle.name}'),
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(
                  width: 120,
                  child: Text(muscle.label, overflow: TextOverflow.ellipsis),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: sets / max,
                      minHeight: 10,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    formatNumber(sets),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _EmptyDashboard extends StatelessWidget {
  const _EmptyDashboard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.insights_outlined,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text('Noch keine Trainings', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Nach deinem ersten Training siehst du hier deine Statistik: '
              'Trainingsserie, Zeit, Volumen und Sätze pro Muskel.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('emptyAchievements'),
              onPressed: () => context.go(AppRoutes.achievements),
              icon: const Icon(Icons.military_tech_outlined),
              label: const Text('Abzeichen ansehen'),
            ),
          ],
        ),
      ),
    );
  }
}
