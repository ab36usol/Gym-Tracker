import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/muscles/muscle_selection.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/exercises/presentation/equipment_icon.dart';
import 'package:gym_tracker/features/exercises/presentation/exercise_guide_section.dart';
import 'package:gym_tracker/features/progress/application/progress_providers.dart';
import 'package:gym_tracker/features/progress/presentation/exercise_stats.dart';
import 'package:gym_tracker/widgets/async_detail_page.dart';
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
    return asyncDetailPage(
      exercise,
      notFound: 'Übung nicht gefunden',
      builder: (e) => _DetailScaffold(exercise: e),
    );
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
            if (exercise.tracking.isTimed)
              Chip(
                key: const Key('trackingChip'),
                avatar: const Icon(Icons.timer_outlined, size: 18),
                label: Text(exercise.tracking.label),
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
        ExerciseGuideSection(exercise: exercise),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                exercise.tracking.isTimed
                    ? 'Fortschritt'
                    : 'Stärke-Einschätzung',
                style: theme.textTheme.titleMedium,
              ),
            ),
            TextButton.icon(
              key: const Key('showProgress'),
              onPressed: () {
                ref
                    .read(progressSelectionProvider.notifier)
                    .selectExercise(exercise.id);
                context.go(AppRoutes.progress);
              },
              icon: const Icon(Icons.show_chart),
              label: const Text('Diagramm'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (!exercise.tracking.isTimed) ...[
          StrengthEstimateCard(exerciseId: exercise.id),
          const SizedBox(height: 24),
          Text('Bestwerte', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
        ],
        PersonalRecordsCard(
          exerciseId: exercise.id,
          tracking: exercise.tracking,
        ),
        const SizedBox(height: 24),
        Text('Verlauf', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        ExerciseHistoryList(exerciseId: exercise.id),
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
