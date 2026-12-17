import 'package:gym_tracker/core/theme/app_theme.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/calculations/muscle_heatmap.dart';
import 'package:gym_tracker/domain/calculations/records.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/share/training_share.dart';
import 'package:gym_tracker/widgets/app_icon/app_icon_painter.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Logical width of the share image; rendered with [kSharePixelRatio]
/// → 1080 px (sharp in messengers, still small as PNG).
const double kShareCardWidth = 360;
const double kSharePixelRatio = 3;

/// The image that is shared: one compact card with date, totals, records,
/// muscle map and exercises. Always light, independent of the app theme,
/// so it looks the same in every chat.
class TrainingShareCard extends StatelessWidget {
  const TrainingShareCard({required this.summary, super.key});

  static const double _muscleMapHeight = 220;

  final TrainingShareSummary summary;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.light(),
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          return SizedBox(
            width: kShareCardWidth,
            child: Material(
              color: scheme.surface,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(summary: summary),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: _Stats(summary: summary),
                  ),
                  if (summary.records.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: _Records(lines: summary.recordLines),
                    ),
                  // Laid out wide (front + back side by side), then scaled
                  // down as a whole to keep the image compact.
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Text(
                      'Erstellt mit Gym Tracker',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.outline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.summary});

  final TrainingShareSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const onHeader = Colors.white;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFB71C1C), Color(0xFF7F1D1D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          const AppIconPreview(style: AppIconStyle.defaultStyle, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.title,
                  key: const Key('shareTitle'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: onHeader,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  DateFormat(
                    'EEEE, d. MMMM yyyy',
                    'de_DE',
                  ).format(summary.date),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: onHeader.withValues(alpha: 0.85),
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

class _Stats extends StatelessWidget {
  const _Stats({required this.summary});

  final TrainingShareSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget stat(String key, IconData icon, String value, String label) =>
        Expanded(
          child: Column(
            key: Key(key),
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.primary),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(label, style: theme.textTheme.labelSmall),
            ],
          ),
        );
    return Row(
      children: [
        stat(
          'shareDuration',
          Icons.timer_outlined,
          formatHoursMinutes(summary.duration),
          'Dauer',
        ),
        stat('shareSets', Icons.repeat, '${summary.workingSets}', 'Sätze'),
        stat(
          'shareVolume',
          Icons.stacked_bar_chart,
          formatVolume(summary.volume.roundToDouble()),
          'Volumen',
        ),
        stat(
          'shareExercises',
          Icons.fitness_center,
          '${summary.exercises.length}',
          'Übungen',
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
