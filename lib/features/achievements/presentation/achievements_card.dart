import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:gym_tracker/domain/achievements/achievements.dart';
import 'package:gym_tracker/features/achievements/application/achievement_providers.dart';
import 'package:gym_tracker/features/achievements/presentation/achievement_badge.dart';
import 'package:material_ui/material_ui.dart';

/// Summary on the progress overview: reached tiers and the latest badges.
class AchievementsCard extends ConsumerWidget {
  const AchievementsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final statuses = ref.watch(achievementsProvider).value;
    if (statuses == null) return const SizedBox.shrink();
    final totals = achievementTotals(statuses);
    final latest = latestUnlocks(statuses, limit: 4);
    return Card(
      key: const Key('achievementsCard'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go(AppRoutes.achievements),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Abzeichen',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    '${totals.reached} / ${totals.total}',
                    key: const Key('achievementsCardTotals'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 8),
              if (latest.isEmpty)
                const Text(
                  'Noch keine – dein erstes Training bringt dir das erste '
                  'Abzeichen.',
                )
              else
                Row(
                  children: [
                    for (final u in latest)
                      Expanded(
                        child: Column(
                          children: [
                            AchievementBadge(
                              status: u.status,
                              tier: u.tier,
                              size: 56,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              u.status.def.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    // Keep the badges at a fixed size with fewer unlocks.
                    for (var i = latest.length; i < 4; i++)
                      const Expanded(child: SizedBox.shrink()),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
