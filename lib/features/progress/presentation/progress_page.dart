import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/constants/layout.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/features/body/presentation/body_view.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/progress/application/progress_providers.dart';
import 'package:gym_tracker/features/progress/presentation/dashboard_view.dart';
import 'package:gym_tracker/features/progress/presentation/exercise_stats.dart';
import 'package:gym_tracker/features/progress/presentation/progress_chart.dart';
import 'package:material_ui/material_ui.dart';

/// Progress per exercise: weekly chart (1RM / max weight / volume), strength
/// estimate with training weights, records and recent sets.
class ProgressPage extends ConsumerWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trained = ref.watch(trainedExercisesProvider);
    final selection = ref.watch(progressSelectionProvider);

    final exerciseView = switch (trained) {
      AsyncData(:final value) when value.isEmpty => const _NoData(),
      AsyncData(:final value) => _ProgressContent(
        trained: value,
        // Preselected exercise if it has data, otherwise the latest one.
        exerciseId: value.any((t) => t.exerciseId == selection.exerciseId)
            ? selection.exerciseId!
            : value.first.exerciseId,
        range: selection.range,
        metric: selection.metric,
      ),
      AsyncError(:final error) => Center(child: Text('Fehler: $error')),
      _ => const Center(child: CircularProgressIndicator()),
    };

    // Three segments with icons only fit from tablet width on.
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.compact;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fortschritt'),
        actions: [
          if (selection.view == ProgressView.overview)
            IconButton(
              key: const Key('shareStats'),
              tooltip: 'Statistik teilen',
              icon: const Icon(Icons.share),
              onPressed: () => unawaited(context.push(AppRoutes.shareStats)),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<ProgressView>(
                key: const Key('progressView'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: ProgressView.overview,
                    icon: wide ? const Icon(Icons.insights_outlined) : null,
                    label: const Text(
                      'Übersicht',
                      key: Key('progressView_overview'),
                    ),
                  ),
                  ButtonSegment(
                    value: ProgressView.exercise,
                    icon: wide ? const Icon(Icons.show_chart) : null,
                    label: const Text(
                      'Pro Übung',
                      key: Key('progressView_exercise'),
                    ),
                  ),
                  ButtonSegment(
                    value: ProgressView.body,
                    icon: wide
                        ? const Icon(Icons.monitor_weight_outlined)
                        : null,
                    label: const Text('Körper', key: Key('progressView_body')),
                  ),
                ],
                selected: {selection.view},
                onSelectionChanged: (s) => ref
                    .read(progressSelectionProvider.notifier)
                    .setView(s.single),
              ),
            ),
          ),
        ),
      ),
      body: switch (selection.view) {
        ProgressView.overview => const DashboardView(),
        ProgressView.exercise => exerciseView,
        ProgressView.body => const BodyView(),
      },
    );
  }
}

class _NoData extends StatelessWidget {
  const _NoData();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.show_chart, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'Noch keine Trainingsdaten',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Sobald du Sätze abhakst, siehst du hier deinen Fortschritt pro '
              'Übung, dein geschätztes 1RM und dein ideales Trainingsgewicht.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressContent extends ConsumerWidget {
  const _ProgressContent({
    required this.trained,
    required this.exerciseId,
    required this.range,
    required this.metric,
  });

  final List<TrainedExercise> trained;
  final int exerciseId;
  final ProgressRange range;

  /// Selected metric; replaced by the exercise's default if it does not
  /// fit (e.g. 1RM for a plank).
  final ProgressMetric metric;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final exercises = {
      for (final e
          in ref.watch(allExercisesProvider).value ?? const <Exercise>[])
        e.id: e,
    };
    final selection = ref.read(progressSelectionProvider.notifier);
    final tracking =
        exercises[exerciseId]?.tracking ?? ExerciseTracking.weightReps;
    final metrics = ProgressMetric.forTracking(tracking);
    final metric = metrics.contains(this.metric) ? this.metric : metrics.first;

    final chartSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ExerciseSelector(
          name: exercises[exerciseId]?.name ?? '…',
          onTap: () => unawaited(
            _pickExercise(context, ref, exercises).then((id) {
              if (id != null) selection.selectExercise(id);
            }),
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<ProgressRange>(
          key: const Key('progressRange'),
          showSelectedIcon: false,
          segments: [
            for (final r in ProgressRange.values)
              ButtonSegment(value: r, label: Text(r.label)),
          ],
          selected: {range},
          onSelectionChanged: (s) => selection.setRange(s.single),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final m in metrics)
              ChoiceChip(
                key: Key('metric_${m.name}'),
                label: Text(m.label),
                selected: m == metric,
                onSelected: (_) => selection.setMetric(m),
              ),
          ],
        ),
        const SizedBox(height: 8),
        _ChartCard(exerciseId: exerciseId, range: range, metric: metric),
      ],
    );

    final details = [
      if (!tracking.isTimed) ...[
        Text('Stärke-Einschätzung', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        StrengthEstimateCard(exerciseId: exerciseId),
        const SizedBox(height: 16),
      ],
      Text('Persönliche Rekorde', style: theme.textTheme.titleMedium),
      const SizedBox(height: 4),
      PersonalRecordsCard(exerciseId: exerciseId, tracking: tracking),
      const SizedBox(height: 16),
      Text('Letzte Trainings', style: theme.textTheme.titleMedium),
      const SizedBox(height: 4),
      ExerciseHistoryList(exerciseId: exerciseId, maxEntries: 5),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= Breakpoints.expanded) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [chartSection],
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                flex: 2,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: details,
                ),
              ),
            ],
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [chartSection, const SizedBox(height: 16), ...details],
        );
      },
    );
  }

  Future<int?> _pickExercise(
    BuildContext context,
    WidgetRef ref,
    Map<int, Exercise> exercises,
  ) => showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.7,
      child: ListView.builder(
        itemCount: trained.length,
        itemBuilder: (context, i) {
          final t = trained[i];
          return ListTile(
            key: Key('progressExercise_${t.exerciseId}'),
            selected: t.exerciseId == exerciseId,
            title: Text(exercises[t.exerciseId]?.name ?? '…'),
            subtitle: Text(
              'zuletzt ${formatShortDate(t.lastTrained)} · '
              '${formatCount(t.sessionCount, 'Training', 'Trainings')}',
            ),
            onTap: () => Navigator.pop(context, t.exerciseId),
          );
        },
      ),
    ),
  );
}

class _ExerciseSelector extends StatelessWidget {
  const _ExerciseSelector({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      key: const Key('progressExercisePicker'),
      leading: const Icon(Icons.fitness_center),
      title: Text(name, style: Theme.of(context).textTheme.titleMedium),
      subtitle: const Text('Übung wechseln'),
      trailing: const Icon(Icons.expand_more),
      onTap: onTap,
    ),
  );
}

class _ChartCard extends ConsumerWidget {
  const _ChartCard({
    required this.exerciseId,
    required this.range,
    required this.metric,
  });

  final int exerciseId;
  final ProgressRange range;
  final ProgressMetric metric;

  String _value(double v) => formatProgressValue(metric, v);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final weeks = ref.watch(weeklyProgressProvider(exerciseId, range));
    final points = chartPoints(weeks.value ?? const [], metric);

    final Widget body;
    if (weeks.isLoading && weeks.value == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (points.isEmpty) {
      body = Center(
        child: Text(
          metric.unit == ProgressUnit.kg && metric != ProgressMetric.volume
              ? 'Keine Sätze mit Gewicht in diesem Zeitraum.'
              : 'Keine Daten in diesem Zeitraum.',
          textAlign: TextAlign.center,
        ),
      );
    } else {
      body = ProgressChart(points: points, metric: metric);
    }

    final last = points.lastOrNull;
    final change = points.length < 2 ? null : last!.y - points.first.y;
    final recordColor = Colors.amber.shade700;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (last != null)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 8,
                  children: [
                    Text(
                      _value(last.y),
                      key: const Key('chartLatest'),
                      style: theme.textTheme.headlineSmall,
                    ),
                    if (change != null)
                      Text(
                        '${change >= 0 ? '+' : '−'}${_value(change.abs())} '
                        'seit ${formatShortDate(points.first.weekStart)}',
                        key: const Key('chartChange'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: change >= 0
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            SizedBox(height: 220, child: body),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.circle, size: 10, color: recordColor),
                const SizedBox(width: 4),
                Text('neuer Rekord', style: theme.textTheme.labelSmall),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    switch (metric) {
                      ProgressMetric.volume =>
                        'Ein Punkt pro Woche (Volumen summiert)',
                      ProgressMetric.totalDuration ||
                      ProgressMetric.totalDistance =>
                        'Ein Punkt pro Woche (Summe)',
                      _ => 'Ein Punkt pro Woche (bester Wert)',
                    },
                    style: theme.textTheme.labelSmall,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
