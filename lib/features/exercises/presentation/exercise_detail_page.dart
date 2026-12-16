import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/muscles/muscle_selection.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/exercises/presentation/equipment_icon.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_role_legend.dart';
import 'package:material_ui/material_ui.dart';

/// Width from which the muscle map is shown beside the details.
const double _kTwoColumnMinWidth = 760;

class ExerciseDetailPage extends ConsumerWidget {
  const ExerciseDetailPage({required this.exerciseId, super.key});

  final int exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = ref.watch(exerciseByIdProvider(exerciseId));
    return switch (exercise) {
      AsyncData(value: final e?) => _DetailScaffold(exercise: e),
      AsyncData() => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Übung nicht gefunden')),
      ),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Fehler: $error')),
      ),
      _ => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _DetailScaffold extends ConsumerWidget {
  const _DetailScaffold({required this.exercise});

  final Exercise exercise;

  Future<void> _toggleArchived(BuildContext context, WidgetRef ref) async {
    final archive = !exercise.isArchived;
    await ref
        .read(exerciseRepositoryProvider)
        .setArchived(exercise.id, archived: archive);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          archive
              ? '„${exercise.name}“ ausgeblendet'
              : '„${exercise.name}“ wieder eingeblendet',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final map = Column(
      children: [
        MuscleMap(intensities: roleIntensities(exercise.muscles)),
        const MuscleRoleLegend(),
      ],
    );
    final info = _ExerciseInfo(exercise: exercise);

    return Scaffold(
      appBar: AppBar(
        title: Text(exercise.name),
        actions: [
          IconButton(
            tooltip: 'Bearbeiten',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.go(AppRoutes.exerciseEdit(exercise.id)),
          ),
          PopupMenuButton<void>(
            tooltip: 'Weitere Optionen',
            itemBuilder: (context) => [
              PopupMenuItem(
                onTap: () => unawaited(_toggleArchived(context, ref)),
                child: Text(exercise.isArchived ? 'Einblenden' : 'Ausblenden'),
              ),
            ],
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= _kTwoColumnMinWidth) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 340,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: map,
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [info],
                  ),
                ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: map,
                ),
              ),
              const SizedBox(height: 8),
              info,
            ],
          );
        },
      ),
    );
  }
}

class _ExerciseInfo extends ConsumerWidget {
  const _ExerciseInfo({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final primary = exercise.primaryMuscles.map((m) => m.label).join(', ');
    final secondary = exercise.secondaryMuscles.map((m) => m.label).join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(
              avatar: Icon(equipmentIcon(exercise.equipment), size: 18),
              label: Text(exercise.equipment.label),
            ),
            if (exercise.isCustom) const Chip(label: Text('Eigene Übung')),
            if (exercise.isArchived) const Chip(label: Text('Ausgeblendet')),
          ],
        ),
        if (exercise.description != null) ...[
          const SizedBox(height: 12),
          Text(exercise.description!, style: theme.textTheme.bodyLarge),
        ],
        const SizedBox(height: 12),
        _LabeledValue(label: 'Primär', value: primary),
        if (secondary.isNotEmpty)
          _LabeledValue(label: 'Sekundär', value: secondary),
        const SizedBox(height: 24),
        Text('Bestwerte', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        _RecordsCard(exerciseId: exercise.id),
        const SizedBox(height: 24),
        Text('Verlauf', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        _History(exerciseId: exercise.id),
      ],
    );
  }
}

class _LabeledValue extends StatelessWidget {
  const _LabeledValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          TextSpan(text: value),
        ],
      ),
    ),
  );
}

class _RecordsCard extends ConsumerWidget {
  const _RecordsCard({required this.exerciseId});

  final int exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(exerciseRecordsProvider(exerciseId));
    return Card(
      child: switch (records) {
        AsyncData(:final value) when value.heaviestWeight == null =>
          const ListTile(
            leading: Icon(Icons.emoji_events_outlined),
            title: Text('Noch keine Bestwerte'),
            subtitle: Text('Trainiere diese Übung, um Rekorde zu sammeln.'),
          ),
        AsyncData(:final value) => Column(
          children: [
            _recordTile(
              Icons.fitness_center,
              'Max. Gewicht',
              value.heaviestWeight,
              (s) => formatWeight(s.maxWeight),
            ),
            _recordTile(
              Icons.trending_up,
              'Geschätztes 1RM',
              value.bestEstimatedOneRepMax,
              (s) => formatWeight(s.bestEstimatedOneRepMax),
            ),
            _recordTile(
              Icons.stacked_bar_chart,
              'Bestes Volumen (Einheit)',
              value.highestVolume,
              (s) => formatVolume(s.volume),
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

  Widget _recordTile(
    IconData icon,
    String title,
    SessionExerciseSummary? record,
    String Function(SessionExerciseSummary) value,
  ) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: record == null ? null : Text(formatShortDate(record.date)),
    trailing: Text(
      record == null ? '–' : value(record),
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
    ),
  );
}

class _History extends ConsumerWidget {
  const _History({required this.exerciseId});

  final int exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(exerciseHistoryProvider(exerciseId));
    return switch (history) {
      AsyncData(:final value) when value.isEmpty => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('Noch kein Training mit dieser Übung.'),
      ),
      AsyncData(:final value) => Column(
        children: [for (final entry in value) _HistoryTile(entry: entry)],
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
    final sets = entry.sets
        .map((s) => '${s.isWarmup ? 'A: ' : ''}${formatSet(s.reps, s.weight)}')
        .join('  ·  ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(formatDate(entry.session.date)),
      subtitle: Text(sets),
    );
  }
}
