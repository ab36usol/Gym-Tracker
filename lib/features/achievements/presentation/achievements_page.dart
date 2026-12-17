import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/achievements/achievements.dart';
import 'package:gym_tracker/features/achievements/application/achievement_providers.dart';
import 'package:gym_tracker/features/achievements/presentation/achievement_badge.dart';
import 'package:material_ui/material_ui.dart';

/// German name of a tier: "Bronze", ..., or null for one-off badges.
String? tierName(int tier, int tierCount) =>
    switch (badgeTierOf(tier, tierCount)) {
      BadgeTier.bronze => 'Bronze',
      BadgeTier.silver => 'Silber',
      BadgeTier.gold => 'Gold',
      BadgeTier.platinum => 'Platin',
      null => null,
    };

/// "37 / 50 Trainings", "1,4 / 10 t".
String progressText(AchievementStatus s) {
  final def = s.def;
  String n(double v) => formatNumber(
    def.decimals == 0 ? v.floorToDouble() : v,
    decimals: def.decimals,
  );
  final next = s.nextThreshold;
  final unit = def.unit.isEmpty ? '' : ' ${def.unit}';
  return next == null
      ? '${n(s.value)}$unit'
      : '${n(s.value)} / ${n(next)}$unit';
}

/// All achievements, grouped by category. Tap opens details.
class AchievementsPage extends ConsumerWidget {
  const AchievementsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statuses = ref.watch(achievementsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Abzeichen')),
      body: switch (statuses) {
        AsyncData(:final value) => _Content(statuses: value),
        AsyncError(:final error) => Center(child: Text('Fehler: $error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.statuses});

  final List<AchievementStatus> statuses;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = achievementTotals(statuses);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${totals.reached} von ${totals.total} Stufen erreicht',
                  key: const Key('achievementTotals'),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: totals.total == 0 ? 0 : totals.reached / totals.total,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 8),
                Text(
                  'Abzeichen werden aus deinem Trainingsverlauf berechnet – '
                  'auch ältere Trainings zählen. Manche sind geheim.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        for (final category in AchievementCategory.values) ...[
          const SizedBox(height: 16),
          Text(category.label, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              // 3 columns on phones, more on wide screens.
              final columns = (constraints.maxWidth / 128).floor().clamp(3, 8);
              final width =
                  (constraints.maxWidth - (columns - 1) * 8) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in statuses)
                    if (s.def.category == category)
                      SizedBox(
                        width: width,
                        child: _Tile(status: s),
                      ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.status});

  final AchievementStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = status;
    final String subtitle;
    if (s.isHidden) {
      subtitle = 'Geheim';
    } else if (s.isComplete) {
      subtitle = tierName(s.level - 1, s.def.tierCount) ?? 'Geschafft';
    } else {
      subtitle = progressText(s);
    }
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('achievement_${s.def.key}'),
        onTap: () => unawaited(showAchievementDetails(context, s)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
          child: Column(
            children: [
              AchievementBadge(status: s, size: 64),
              const SizedBox(height: 6),
              Text(
                s.isHidden ? '???' : s.def.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (!s.isComplete && !s.isHidden) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: s.progressToNext,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Details: big badge, description, all tiers with dates, progress.
Future<void> showAchievementDetails(
  BuildContext context,
  AchievementStatus status,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) {
    final theme = Theme.of(context);
    final s = status;
    final def = s.def;
    return SingleChildScrollView(
      key: const Key('achievementDetails'),
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        children: [
          AchievementBadge(status: s, size: 120),
          const SizedBox(height: 12),
          Text(
            s.isHidden ? 'Geheimes Abzeichen' : def.name,
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            s.isHidden
                ? 'Was du dafür tun musst, verrät die App erst, wenn du es '
                      'geschafft hast.'
                : def.description,
            textAlign: TextAlign.center,
          ),
          if (!s.isHidden) ...[
            const SizedBox(height: 16),
            for (var t = 0; t < def.tierCount; t++)
              ListTile(
                key: Key('achievementTier_$t'),
                contentPadding: EdgeInsets.zero,
                leading: AchievementBadge(status: s, tier: t, size: 44),
                title: Text(
                  [?tierName(t, def.tierCount), def.tierLabels[t]].join(' · '),
                ),
                subtitle: Text(
                  t < s.level
                      ? 'Erreicht am ${formatShortDate(s.unlockedAt[t])}'
                      : 'Noch nicht erreicht',
                ),
                trailing: t < s.level
                    ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                    : null,
              ),
            if (!s.isComplete) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: s.progressToNext,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 4),
              Text(
                progressText(s),
                key: const Key('achievementProgress'),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ],
      ),
    );
  },
);
