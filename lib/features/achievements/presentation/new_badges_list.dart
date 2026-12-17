import 'package:gym_tracker/domain/achievements/achievements.dart';
import 'package:gym_tracker/features/achievements/presentation/achievement_badge.dart';
import 'package:gym_tracker/features/achievements/presentation/achievements_page.dart';
import 'package:material_ui/material_ui.dart';

/// "Neue Abzeichen" in the dialog after a training.
class NewBadgesList extends StatelessWidget {
  const NewBadgesList({required this.unlocks, super.key});

  final List<AchievementUnlock> unlocks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      key: const Key('newBadges'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          unlocks.length == 1 ? 'Neues Abzeichen!' : 'Neue Abzeichen!',
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        for (final u in unlocks)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                AchievementBadge(status: u.status, tier: u.tier, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          u.status.def.name,
                          ?tierName(u.tier, u.status.def.tierCount),
                        ].join(' · '),
                        style: theme.textTheme.labelLarge,
                      ),
                      Text(
                        u.status.def.tierLabels[u.tier],
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
