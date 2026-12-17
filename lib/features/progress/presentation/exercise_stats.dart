import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/calculations/strength.dart';
import 'package:gym_tracker/domain/calculations/strength_estimate.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/progress/application/progress_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Training goal for a rep count in the training-weight table.
String _goalForReps(int reps) => switch (reps) {
  <= 5 => 'Maximalkraft',
  <= 8 => 'Kraft & Muskelaufbau',
  <= 12 => 'Muskelaufbau',
  _ => 'Kraftausdauer',
};

/// Personal 1RM estimate, ideal hypertrophy weight, training-weight table
/// and an explanation of the formula.
class StrengthEstimateCard extends ConsumerWidget {
  const StrengthEstimateCard({required this.exerciseId, super.key});

  final int exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estimate = ref.watch(oneRepMaxEstimateProvider(exerciseId));
    return Card(
      key: const Key('strengthEstimate'),
      child: switch (estimate) {
        AsyncData(value: final e?) => _EstimateContent(estimate: e),
        AsyncData() => const ListTile(
          leading: Icon(Icons.calculate_outlined),
          title: Text('Noch keine Einschätzung möglich'),
          subtitle: Text(
            'Sobald du Sätze mit Gewicht abhakst, wird hier dein 1RM '
            'geschätzt und ein ideales Trainingsgewicht vorgeschlagen.',
          ),
        ),
        AsyncError(:final error) => ListTile(title: Text('Fehler: $error')),
        _ => const SizedBox(
          height: 72,
          child: Center(child: CircularProgressIndicator()),
        ),
      },
    );
  }
}

class _EstimateContent extends StatelessWidget {
  const _EstimateContent({required this.estimate});

  final OneRepMaxEstimate estimate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final oneRm = estimate.oneRepMax;
    final ideal = weightForReps(oneRm, kHypertrophyReps);
    final source =
        '${formatSet(estimate.reps, estimate.weight)} '
        'am ${formatShortDate(estimate.date)}';
    final quality = switch (estimate.quality) {
      EstimateQuality.exact =>
        'Echter Satz mit 1 Wiederholung – kein Schätzwert.',
      EstimateQuality.good =>
        'Zuverlässige Schätzung (Satz mit ≤ $kReliableRepLimit Wdh.).',
      EstimateQuality.rough =>
        'Nur grobe Schätzung – Sätze mit mehr als $kReliableRepLimit Wdh. '
            'sind ungenauer.',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Dein geschätztes 1RM', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '≈ ${formatCalculatedWeight(oneRm)}',
            key: const Key('estimatedOneRm'),
            style: theme.textTheme.headlineMedium?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            estimate.isRecent
                ? 'Basis: dein bester Satz der letzten 8 Wochen, $source.'
                : 'Basis: dein bester Satz, $source '
                      '(älter als 8 Wochen – evtl. nicht mehr aktuell).',
          ),
          const SizedBox(height: 2),
          Text(
            quality,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.fitness_center, color: scheme.onPrimaryContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ideales Trainingsgewicht für Muskelaufbau',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        Text(
                          'ca. ${formatWeight(roundToStep(ideal))} '
                          '× $kHypertrophyReps Wdh.',
                          key: const Key('idealWeight'),
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '≈ ${formatPercent(oneRepMaxShareForReps(kHypertrophyReps))}'
                          ' deines 1RM, 3–4 Sätze bis kurz vor dem '
                          'Muskelversagen',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _TrainingWeightTable(oneRepMax: oneRm),
          _FormulaExplanation(estimate: estimate),
        ],
      ),
    );
  }
}

class _TrainingWeightTable extends StatelessWidget {
  const _TrainingWeightTable({required this.oneRepMax});

  final double oneRepMax;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final head = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    TableRow row(List<Widget> cells, {bool highlight = false}) => TableRow(
      decoration: highlight
          ? BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
            )
          : null,
      children: [
        for (final c in cells)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
            child: c,
          ),
      ],
    );

    return Table(
      key: const Key('trainingWeightTable'),
      columnWidths: const {
        0: IntrinsicColumnWidth(),
        1: IntrinsicColumnWidth(),
        2: FlexColumnWidth(),
      },
      children: [
        row([
          Text('Wdh.', style: head),
          Text('Gewicht', style: head),
          Text('Ziel', style: head),
        ]),
        for (final reps in kTrainingWeightReps)
          row([
            Text('$reps'),
            Text(
              formatWeight(roundToStep(weightForReps(oneRepMax, reps))),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(_goalForReps(reps)),
          ], highlight: reps == kHypertrophyReps),
      ],
    );
  }
}

class _FormulaExplanation extends StatelessWidget {
  const _FormulaExplanation({required this.estimate});

  final OneRepMaxEstimate estimate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final w = estimate.weight;
    final r = estimate.reps;
    final oneRm = estimate.oneRepMax;
    const factor = 1 + kHypertrophyReps / 30;
    final ideal = weightForReps(oneRm, kHypertrophyReps);
    const bold = TextStyle(fontWeight: FontWeight.w600);

    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: const Key('oneRmExplanation'),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        leading: const Icon(Icons.help_outline),
        title: const Text('Wie wird das berechnet?'),
        children: [
          const Text(
            'Das 1RM (One-Rep-Max) ist das Gewicht, das du genau einmal '
            'sauber bewegen könntest. Statt es riskant auszutesten, wird es '
            'aus einem normalen Satz geschätzt – mit der Epley-Formel:',
          ),
          const SizedBox(height: 8),
          const Text('1RM = Gewicht × (1 + Wiederholungen ÷ 30)', style: bold),
          const SizedBox(height: 8),
          Text(
            r == 1
                ? 'Dein Satz: ${formatWeight(w)} × 1 Wdh. – ein Satz mit '
                      'einer Wiederholung zählt direkt als 1RM.'
                : 'Dein Satz: ${formatNumber(w, decimals: 2)} kg × '
                      '(1 + $r ÷ 30) = ${formatCalculatedWeight(estimatedOneRepMax(w, r))}',
            key: const Key('formulaExample'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Umgekehrt ergibt sich das Gewicht für eine gewünschte Anzahl '
            'Wiederholungen:',
          ),
          const SizedBox(height: 8),
          const Text('Gewicht = 1RM ÷ (1 + Wiederholungen ÷ 30)', style: bold),
          const SizedBox(height: 8),
          Text(
            'Für $kHypertrophyReps Wdh.: ${formatNumber(oneRm)} ÷ '
            '${formatNumber(factor)} = ${formatCalculatedWeight(ideal)}, '
            'auf 2,5 kg gerundet ${formatWeight(roundToStep(ideal))}.',
          ),
          const SizedBox(height: 12),
          Text(
            'Am genauesten ist die Schätzung bei 2–$kReliableRepLimit '
            'Wiederholungen. Für Muskelaufbau gelten etwa 8–12 Wiederholungen '
            'pro Satz als ideal; das Gewicht ist richtig, wenn die letzten '
            'ein bis zwei Wiederholungen schwer fallen. Schaffst du mehr, '
            'erhöhe das Gewicht.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// All-time records of an exercise; record values are highlighted.
class PersonalRecordsCard extends ConsumerWidget {
  const PersonalRecordsCard({
    required this.exerciseId,
    this.tracking = ExerciseTracking.weightReps,
    super.key,
  });

  final int exerciseId;
  final ExerciseTracking tracking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(exerciseRecordsProvider(exerciseId));
    return Card(
      key: const Key('personalRecords'),
      child: switch (records) {
        AsyncData(:final value) when tracking.isTimed =>
          value.longestDuration == null
              ? const _NoRecords()
              : Column(
                  children: [
                    _RecordTile(
                      icon: Icons.timer_outlined,
                      title: 'Längste Dauer',
                      record: value.longestDuration,
                      value: (s) => formatSetDuration(s.maxDurationSeconds),
                    ),
                    if (tracking.hasDistance)
                      _RecordTile(
                        icon: Icons.straighten,
                        title: 'Weiteste Distanz',
                        record: value.farthestDistance,
                        value: (s) => formatDistance(s.maxDistanceMeters),
                      ),
                  ],
                ),
        AsyncData(:final value) when value.heaviestWeight == null =>
          const _NoRecords(),
        AsyncData(:final value) => Column(
          children: [
            _RecordTile(
              icon: Icons.fitness_center,
              title: 'Max. Gewicht',
              record: value.heaviestWeight,
              value: (s) => formatWeight(s.maxWeight),
            ),
            _RecordTile(
              icon: Icons.trending_up,
              title: 'Bestes geschätztes 1RM',
              record: value.bestEstimatedOneRepMax,
              value: (s) => formatCalculatedWeight(s.bestEstimatedOneRepMax),
            ),
            _RecordTile(
              icon: Icons.stacked_bar_chart,
              title: 'Bestes Volumen (Einheit)',
              record: value.highestVolume,
              value: (s) => formatVolume(s.volume),
            ),
          ],
        ),
        AsyncError(:final error) => ListTile(title: Text('Fehler: $error')),
        _ => const SizedBox(
          height: 72,
          child: Center(child: CircularProgressIndicator()),
        ),
      },
    );
  }
}

class _NoRecords extends StatelessWidget {
  const _NoRecords();

  @override
  Widget build(BuildContext context) => const ListTile(
    leading: Icon(Icons.emoji_events_outlined),
    title: Text('Noch keine Bestwerte'),
    subtitle: Text('Trainiere diese Übung, um Rekorde zu sammeln.'),
  );
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.icon,
    required this.title,
    required this.record,
    required this.value,
  });

  final IconData icon;
  final String title;
  final SessionExerciseSummary? record;
  final String Function(SessionExerciseSummary) value;

  @override
  Widget build(BuildContext context) {
    final r = record;
    return ListTile(
      leading: Icon(Icons.emoji_events, color: Colors.amber.shade700),
      title: Text(title),
      subtitle: r == null ? null : Text(formatShortDate(r.date)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 6),
          Text(
            r == null ? '–' : value(r),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
        ],
      ),
    );
  }
}

/// Recent sessions of an exercise, every set plainly as "weight × reps"
/// (timed: duration / distance).
class ExerciseHistoryList extends ConsumerWidget {
  const ExerciseHistoryList({
    required this.exerciseId,
    this.maxEntries,
    super.key,
  });

  final int exerciseId;

  /// Show at most this many sessions (null = all loaded).
  final int? maxEntries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(exerciseHistoryProvider(exerciseId));
    return switch (history) {
      AsyncData(:final value) when value.isEmpty => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('Noch kein Training mit dieser Übung.'),
      ),
      AsyncData(:final value) => Column(
        children: [
          for (final entry in value.take(maxEntries ?? value.length))
            _HistoryTile(entry: entry),
        ],
      ),
      AsyncError(:final error) => Text('Fehler: $error'),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry});

  final ExerciseHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final working = entry.sets.where((s) => s.isWorkingSet).toList();
    final best = working.isEmpty
        ? 0.0
        : working
              .map((s) => estimatedOneRepMax(s.weight, s.reps))
              .reduce((a, b) => a > b ? a : b);
    var n = 0;
    return Card.outlined(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    formatDate(entry.session.date),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (best > 0)
                  Text('1RM ≈ ${formatCalculatedWeight(best)}', style: muted),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 16,
              runSpacing: 2,
              children: [
                for (final s in entry.sets)
                  Text(
                    (s.isWarmup
                            ? 'A  ${formatSetEntry(s)}'
                            : '${++n}.  ${formatSetEntry(s)}') +
                        (s.rpe == null ? '' : ' @${formatNumber(s.rpe!)}'),
                    style: s.isWarmup ? muted : theme.textTheme.bodyLarge,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
