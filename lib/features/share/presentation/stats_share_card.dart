import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/stats/dashboard.dart';
import 'package:gym_tracker/domain/stats/dashboard_stats.dart';
import 'package:gym_tracker/features/share/presentation/share_card_parts.dart';
import 'package:gym_tracker/features/share/presentation/share_preview.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:material_ui/material_ui.dart';

/// Most trained exercises shown on the statistics image.
const int kStatsShareTopExercises = 4;

/// Muscles named below the muscle map of the statistics image.
const int kStatsShareTopMuscles = 3;

/// Period line of the statistics image, e.g. "Letzte 4 Wochen · seit
/// 20.11.2026" or "Seit 09.12.2026" (all trainings).
String statsSharePeriod(DashboardStats stats) {
  final from = stats.from;
  final since = from == null ? '' : formatShortDate(from);
  return switch (stats.range) {
    ProgressRange.fourWeeks => 'Letzte 4 Wochen · seit $since',
    ProgressRange.threeMonths => 'Letzte 3 Monate · seit $since',
    ProgressRange.oneYear => 'Letzte 12 Monate · seit $since',
    ProgressRange.all => from == null ? 'Alle Trainings' : 'Seit $since',
  };
}

/// Share image of the statistics overview: totals, streak, Enjoyer title,
/// badges, muscle map of the period, top exercises and trainings per week.
class StatsShareCard extends StatelessWidget {
  const StatsShareCard({
    required this.stats,
    required this.exerciseNames,
    this.badges = (reached: 0, total: 0),
    super.key,
  });

  final DashboardStats stats;

  /// Exercise id → name (for the top exercises).
  final Map<int, String> exerciseNames;

  /// Reached / all badge tiers (not shown while none is reached).
  final ({int reached, int total}) badges;

  @override
  Widget build(BuildContext context) {
    final totals = stats.totals;
    final top = topExercises(stats.usage, limit: kStatsShareTopExercises);
    return ShareCardFrame(
      header: ShareCardHeader(
        title: 'Meine Trainingsstatistik',
        subtitle: statsSharePeriod(stats),
        titleKey: const Key('statsShareTitle'),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Row(
            children: [
              ShareStat(
                key: const Key('statsShareSessions'),
                icon: Icons.fitness_center,
                value: '${totals.sessions}',
                label: 'Trainings',
              ),
              ShareStat(
                icon: Icons.timer_outlined,
                value: formatHoursMinutes(totals.totalDuration),
                label: 'Zeit',
              ),
              ShareStat(
                icon: Icons.repeat,
                value: '${totals.workingSets}',
                label: 'Sätze',
              ),
              ShareStat(
                icon: Icons.stacked_bar_chart,
                value: formatVolume(totals.volume.roundToDouble()),
                label: 'Volumen',
              ),
            ],
          ),
        ),
        if (stats.streakWeeks > 0 || badges.reached > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: _Highlights(streakWeeks: stats.streakWeeks, badges: badges),
          ),
        if (stats.enjoyer.hasTitle)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: _Enjoyer(stats: stats),
          ),
        if (stats.muscleSets.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SizedBox(
              height: 200,
              // Laid out wide (front + back side by side), then scaled down.
              child: FittedBox(
                child: SizedBox(
                  width: 300,
                  child: MuscleMap(
                    intensities: stats.muscleIntensities,
                    showNameLabel: false,
                  ),
                ),
              ),
            ),
          ),
          _TopMuscles(stats: stats),
        ],
        if (top.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: _TopExercises(top: top, names: exerciseNames),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: _Weeks(weeks: stats.weeks),
        ),
      ],
    );
  }
}

class _Highlights extends StatelessWidget {
  const _Highlights({required this.streakWeeks, required this.badges});

  final int streakWeeks;
  final ({int reached, int total}) badges;

  @override
  Widget build(BuildContext context) {
    const text = Color(0xFF5D4037);
    final theme = Theme.of(context);
    Widget chip(
      Key key,
      IconData icon,
      Color color,
      String value,
      String label,
    ) => Expanded(
      child: Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3E0),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: text,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(color: text),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Row(
      spacing: 8,
      children: [
        if (streakWeeks > 0)
          chip(
            const Key('statsShareStreak'),
            Icons.local_fire_department,
            const Color(0xFFF57C00),
            formatCount(streakWeeks, 'Woche', 'Wochen'),
            'in Folge trainiert',
          ),
        if (badges.reached > 0)
          chip(
            const Key('statsShareBadges'),
            Icons.military_tech,
            const Color(0xFFF59E0B),
            '${badges.reached} / ${badges.total}',
            'Abzeichen',
          ),
      ],
    );
  }
}

class _Enjoyer extends StatelessWidget {
  const _Enjoyer({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muscle = stats.enjoyer.muscle;
    final exercise = stats.enjoyer.exercise;
    final onContainer = scheme.onTertiaryContainer;
    return Container(
      key: const Key('statsShareEnjoyer'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.emoji_events, color: scheme.tertiary, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (muscle != null)
                  Text(
                    muscle.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: onContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                if (exercise != null)
                  Text(
                    'Lieblingsübung: ${exercise.names.join(' & ')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: onContainer,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopMuscles extends StatelessWidget {
  const _TopMuscles({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = [
      for (final (muscle, sets) in stats.muscleSets.take(kStatsShareTopMuscles))
        '${muscle.label} ${formatNumber(sets)}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Text(
        'Sätze pro Muskel: $text',
        key: const Key('statsShareMuscles'),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall,
      ),
    );
  }
}

class _TopExercises extends StatelessWidget {
  const _TopExercises({required this.top, required this.names});

  final List<ExerciseUsage> top;
  final Map<int, String> names;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const gap = 6.0;
    const tileWidth = (kShareCardWidth - 32 - gap) / 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Häufigste Übungen', style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final u in top)
              Container(
                width: tileWidth,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      names[u.exerciseId] ?? '…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${formatCount(u.sessions, 'Training', 'Trainings')} · '
                      '${formatSetCount(u.workingSets)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Small bar chart: trainings per week (last [kDashboardWeeks] weeks).
class _Weeks extends StatelessWidget {
  const _Weeks({required this.weeks});

  final List<WeekCount> weeks;

  static const double _maxBarHeight = 48;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final max = weeks.fold(1, (m, w) => w.sessions > m ? w.sessions : m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Trainings pro Woche (letzte ${weeks.length} Wochen)',
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: _maxBarHeight + 16,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, w) in weeks.indexed)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (w.sessions > 0)
                        Text(
                          '${w.sessions}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 9,
                          ),
                        ),
                      Container(
                        height: w.sessions == 0
                            ? 2
                            : _maxBarHeight * w.sessions / max,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: i == weeks.length - 1
                              ? primary
                              : primary.withValues(alpha: 0.45),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
