import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/features/body/application/body_providers.dart';
import 'package:gym_tracker/features/body/presentation/body_chart.dart';
import 'package:gym_tracker/features/body/presentation/measurement_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// History entries shown before "Alle anzeigen".
const int kBodyHistoryPreview = 10;

/// Minimum weight entries before the 7-day average line is drawn.
const int _minEntriesForAverage = 5;

/// "Körper" view of the progress tab: body weight and measurements with
/// chart, change and history. Data stays local (normal backup only).
class BodyView extends ConsumerWidget {
  const BodyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(bodyEntriesProvider);
    return switch (entries) {
      AsyncData(:final value) when value.isEmpty => const _NoBodyData(),
      AsyncData(:final value) => _BodyContent(entries: value),
      AsyncError(:final error) => Center(child: Text('Fehler: $error')),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _NoBodyData extends StatelessWidget {
  const _NoBodyData();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.monitor_weight_outlined,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text('Noch keine Körpermaße', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Trage dein Körpergewicht und auf Wunsch Körperfett und Umfänge '
              'ein, um deine Entwicklung zu sehen. Die Werte bleiben auf '
              'diesem Gerät.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('addMeasurement'),
              onPressed: () => unawaited(showMeasurementSheet(context)),
              icon: const Icon(Icons.add),
              label: const Text('Messung eintragen'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BodyContent extends ConsumerStatefulWidget {
  const _BodyContent({required this.entries});

  final List<BodyEntry> entries;

  @override
  ConsumerState<_BodyContent> createState() => _BodyContentState();
}

class _BodyContentState extends ConsumerState<_BodyContent> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selection = ref.watch(bodySelectionProvider);
    final notifier = ref.read(bodySelectionProvider.notifier);
    final latest = latestPerMetric(widget.entries);
    // Weight is always offered, other metrics once they have data.
    final metrics = [
      for (final m in BodyMetric.values)
        if (m == BodyMetric.weight || latest.containsKey(m)) m,
    ];
    final metric = metrics.contains(selection.metric)
        ? selection.metric
        : BodyMetric.weight;
    final now = ref.watch(clockProvider).now();
    final series = bodySeries(
      widget.entries,
      metric,
      since: selection.range.since(now),
    );
    final allOfMetric = bodySeries(widget.entries, metric);
    final days = bodyEntriesByDay(widget.entries);
    final shownDays = _showAll ? days : days.take(kBodyHistoryPreview);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _LatestCard(metric: metric, series: allOfMetric),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final m in metrics)
              ChoiceChip(
                key: Key('bodyMetric_${m.name}'),
                label: Text(m.label),
                selected: m == metric,
                onSelected: (_) => notifier.setMetric(m),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SegmentedButton<ProgressRange>(
          key: const Key('bodyRange'),
          showSelectedIcon: false,
          segments: [
            for (final r in ProgressRange.values)
              ButtonSegment(value: r, label: Text(r.label)),
          ],
          selected: {selection.range},
          onSelectionChanged: (s) => notifier.setRange(s.single),
        ),
        const SizedBox(height: 8),
        _ChartCard(metric: metric, series: series),
        const SizedBox(height: 16),
        Text('Verlauf', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Card(
          child: Column(
            children: [
              for (final d in shownDays)
                ListTile(
                  key: Key('bodyDay_${formatShortDate(d.date)}'),
                  title: Text(formatDate(d.date)),
                  subtitle: Text(
                    [
                      for (final MapEntry(key: m, :value) in d.values.entries)
                        m == BodyMetric.weight
                            ? formatBodyValue(value, m.unit)
                            : '${m.label} ${formatBodyValue(value, m.unit)}',
                    ].join(' · '),
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () =>
                      unawaited(showMeasurementSheet(context, day: d.date)),
                ),
              if (!_showAll && days.length > kBodyHistoryPreview)
                TextButton(
                  key: const Key('bodyShowAll'),
                  onPressed: () => setState(() => _showAll = true),
                  child: Text('Alle ${days.length} Tage anzeigen'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Latest value of [metric], change over 30 days and the add button.
class _LatestCard extends StatelessWidget {
  const _LatestCard({required this.metric, required this.series});

  final BodyMetric metric;

  /// All entries of [metric], oldest first (may be empty).
  final List<BodyEntry> series;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = series.lastOrNull;
    final change = bodyChange(series);
    Color? changeColor;
    if (change != null && change.change != 0) {
      final good = (change.change < 0) == metric.lowerIsBetter;
      changeColor = metric == BodyMetric.weight
          ? theme
                .colorScheme
                .onSurfaceVariant // gaining can be the goal
          : good
          ? theme.colorScheme.primary
          : theme.colorScheme.onSurfaceVariant;
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(metric.label, style: theme.textTheme.labelLarge),
                  Text(
                    last == null
                        ? '–'
                        : formatBodyValue(last.value, metric.unit),
                    key: const Key('bodyLatest'),
                    style: theme.textTheme.headlineMedium,
                  ),
                  if (last != null)
                    Text(
                      change == null
                          ? 'am ${formatShortDate(last.date)}'
                          : '${change.change >= 0 ? '+' : '−'}'
                                '${formatBodyValue(change.change.abs(), metric.unit)}'
                                ' seit ${formatShortDate(change.since)}',
                      key: const Key('bodyChange'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: changeColor,
                      ),
                    ),
                ],
              ),
            ),
            FilledButton.icon(
              key: const Key('addMeasurement'),
              onPressed: () => unawaited(showMeasurementSheet(context)),
              icon: const Icon(Icons.add),
              label: const Text('Eintragen'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.metric, required this.series});

  final BodyMetric metric;
  final List<BodyEntry> series;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final withAverage =
        metric == BodyMetric.weight && series.length >= _minEntriesForAverage;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 220,
              child: series.isEmpty
                  ? const Center(child: Text('Keine Werte in diesem Zeitraum.'))
                  : BodyChart(
                      series: series,
                      metric: metric,
                      average: withAverage ? movingAverage(series) : null,
                    ),
            ),
            const SizedBox(height: 8),
            Text(
              withAverage
                  ? 'Punkte = Messungen, Linie = 7-Tage-Schnitt'
                  : 'Ein Punkt pro Messung',
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}
