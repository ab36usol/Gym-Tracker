import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/calculations/muscle_heatmap.dart';
import 'package:gym_tracker/domain/calculations/records.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/share/training_share.dart';
import 'package:gym_tracker/features/share/presentation/share_card_parts.dart';
import 'package:gym_tracker/features/share/presentation/share_preview.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The image that is shared: one compact card with date, totals, records,
/// muscle map and exercises.
class TrainingShareCard extends StatelessWidget {
  const TrainingShareCard({required this.summary, super.key});

  static const double _muscleMapHeight = 220;

  final TrainingShareSummary summary;

  @override
  Widget build(BuildContext context) {
    return ShareCardFrame(
      header: ShareCardHeader(
        title: summary.title,
        titleKey: const Key('shareTitle'),
        subtitle: DateFormat(
          'EEEE, d. MMMM yyyy',
          'de_DE',
        ).format(summary.date),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: _Stats(summary: summary),
        ),
        if (summary.records.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: _Records(lines: summary.recordLines),
          ),
        // Laid out wide (front + back side by side), then scaled down as a
        // whole to keep the image compact.
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: SizedBox(
            height: _muscleMapHeight,
            child: FittedBox(
              child: SizedBox(
                width: 300,
                child: MuscleMap(
                  intensities: muscleHeatmapIntensity(
                    summary.musclesByExercise,
                  ),
                  oneSided: summary.oneSided,
                  showNameLabel: false,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: _Exercises(summary: summary),
        ),
      ],
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.summary});

  final TrainingShareSummary summary;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ShareStat(
          key: const Key('shareDuration'),
          icon: Icons.timer_outlined,
          value: formatHoursMinutes(summary.duration),
          label: 'Dauer',
        ),
        ShareStat(
          key: const Key('shareSets'),
          icon: Icons.repeat,
          value: '${summary.workingSets}',
          label: 'Sätze',
        ),
        ShareStat(
          key: const Key('shareVolume'),
          icon: Icons.stacked_bar_chart,
          value: formatVolume(summary.volume.roundToDouble()),
          label: 'Volumen',
        ),
        ShareStat(
          key: const Key('shareExercises'),
          icon: Icons.fitness_center,
          value: '${summary.exercises.length}',
          label: 'Übungen',
        ),
      ],
    );
  }
}

class _Records extends StatelessWidget {
  const _Records({required this.lines});

  /// Exercise name → its records.
  final List<(String, List<SetRecord>)> lines;

  static const _text = Color(0xFF5D4037);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const Key('shareRecords'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.emoji_events, color: Color(0xFFF59E0B), size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lines.length == 1 && lines.single.$2.length == 1
                      ? 'Neuer Rekord!'
                      : 'Neue Rekorde!',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: _text,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                for (final (name, records) in lines.take(kShareMaxRecordLines))
                  Text(
                    '$name: ${records.length == 1 ? _recordText(records.single) : records.map(_shortRecordText).join(' · ')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: _text),
                  ),
                if (lines.length > kShareMaxRecordLines)
                  Text(
                    '+ ${lines.length - kShareMaxRecordLines} weitere',
                    style: theme.textTheme.bodySmall?.copyWith(color: _text),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Without the improvement (two records of one exercise in one line).
  static String _shortRecordText(SetRecord r) => switch (r.kind) {
    RecordKind.weight => formatWeight(r.value),
    RecordKind.oneRepMax => '1RM ${formatCalculatedWeight(r.value)}',
    RecordKind.duration => formatSetDuration(r.value.round()),
    RecordKind.distance => formatDistance(r.value.round()),
  };

  static String _recordText(SetRecord r) => switch (r.kind) {
    RecordKind.weight =>
      '${formatWeight(r.value)} (+${formatWeight(r.improvement)})',
    RecordKind.oneRepMax =>
      '1RM ${formatCalculatedWeight(r.value)} '
          '(+${formatCalculatedWeight(r.improvement)})',
    RecordKind.duration =>
      '${formatSetDuration(r.value.round())} '
          '(+${formatSetDuration(r.improvement.round())})',
    RecordKind.distance =>
      '${formatDistance(r.value.round())} '
          '(+${formatDistance(r.improvement.round())})',
  };
}

class _Exercises extends StatelessWidget {
  const _Exercises({required this.summary});

  final TrainingShareSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Two columns keep the image compact.
    const gap = 6.0;
    const tileWidth = (kShareCardWidth - 32 - gap) / 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final e in summary.shownExercises)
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
                      e.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${formatSetCount(e.workingSets)} · '
                      'Top ${formatSetEntry(e.bestSet)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (summary.hiddenExercises > 0)
          Text(
            '+ ${formatExerciseCount(summary.hiddenExercises)}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }
}
