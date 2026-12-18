import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/domain/achievements/achievements.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/features/achievements/application/achievement_providers.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/progress/application/progress_providers.dart';
import 'package:gym_tracker/features/share/presentation/share_preview.dart';
import 'package:gym_tracker/features/share/presentation/stats_share_card.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Preview of the statistics overview as an image + "Teilen". The range is
/// the one of the "Übersicht" view and can be changed here.
class ShareStatsPage extends ConsumerWidget {
  const ShareStatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(dashboardRangeProvider);
    final stats = ref.watch(dashboardStatsProvider);
    final exercises = ref.watch(allExercisesProvider).value ?? const [];
    final statuses = ref.watch(achievementsProvider).value;
    final badges = statuses == null
        ? (reached: 0, total: 0)
        : achievementTotals(statuses);

    final rangeSelector = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<ProgressRange>(
          key: const Key('statsShareRange'),
          showSelectedIcon: false,
          segments: [
            for (final r in ProgressRange.values)
              ButtonSegment(
                value: r,
                label: Text(r.label, key: Key('statsShareRange_${r.name}')),
              ),
          ],
          selected: {range},
          onSelectionChanged: (s) =>
              ref.read(dashboardRangeProvider.notifier).select(s.single),
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Statistik teilen')),
      body: switch (stats) {
        AsyncValue(:final value?) when value.totals.sessions == 0 => Column(
          children: [
            rangeSelector,
            const Expanded(
              child: Center(
                key: Key('statsShareEmpty'),
                child: Text(
                  'Keine abgeschlossenen Trainings in diesem Zeitraum.',
                ),
              ),
            ),
          ],
        ),
        // Keeps showing the previous range while a new one loads.
        AsyncValue(:final value?) => SharePreview(
          top: rangeSelector,
          card: StatsShareCard(
            stats: value,
            exerciseNames: {for (final e in exercises) e.id: e.name},
            badges: badges,
          ),
          fileName:
              'statistik_${DateFormat('yyyy-MM-dd').format(value.to)}.png',
          text: 'Meine Trainingsstatistik 💪',
        ),
        AsyncError(:final error) => Center(child: Text('Fehler: $error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
