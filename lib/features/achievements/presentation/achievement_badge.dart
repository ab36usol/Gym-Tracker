import 'package:gym_tracker/domain/achievements/achievements.dart';
import 'package:gym_tracker/widgets/achievement_badge/achievement_badge_painter.dart';
import 'package:material_ui/material_ui.dart';

export 'package:gym_tracker/widgets/achievement_badge/achievement_badge_painter.dart';

/// Colour and emblem(s) of an achievement (one emblem, or one per tier).
typedef AchievementLook = ({Color accent, List<BadgeEmblem> emblems});

const Map<String, AchievementLook> kAchievementLooks = {
  'first_training': (
    accent: Color(0xFFE53935),
    emblems: [IconEmblem(Icons.flag)],
  ),
  'trainings': (
    accent: Color(0xFFC62828),
    emblems: [IconEmblem(Icons.fitness_center)],
  ),
  'streak': (
    accent: Color(0xFFEF6C00),
    emblems: [IconEmblem(Icons.local_fire_department)],
  ),
  'sets': (accent: Color(0xFF6D4C41), emblems: [IconEmblem(Icons.repeat)]),
  'volume': (
    accent: Color(0xFF3949AB),
    emblems: [
      IconEmblem(Icons.local_shipping),
      IconEmblem(Icons.water),
      IconEmblem(Icons.flight),
      IconEmblem(Icons.rocket_launch),
    ],
  ),
  'records': (
    accent: Color(0xFFFF8F00),
    emblems: [IconEmblem(Icons.emoji_events)],
  ),
  'bench': (
    accent: Color(0xFF5E35B1),
    emblems: [TextEmblem('50'), TextEmblem('75'), TextEmblem('100')],
  ),
  'club100': (accent: Color(0xFFB71C1C), emblems: [TextEmblem('100')]),
  'big_three': (
    accent: Color(0xFF4E342E),
    emblems: [
      TextEmblem('300'),
      TextEmblem('400'),
      TextEmblem('500'),
      TextEmblem('600'),
    ],
  ),
  'bodyweight': (
    accent: Color(0xFF00838F),
    emblems: [TextEmblem('1×'), TextEmblem('1,5×'), TextEmblem('2×')],
  ),
  'cartographer': (
    accent: Color(0xFF00897B),
    emblems: [IconEmblem(Icons.accessibility_new)],
  ),
  'allrounder': (
    accent: Color(0xFF2E7D32),
    emblems: [IconEmblem(Icons.all_inclusive)],
  ),
  'explorer': (accent: Color(0xFF43A047), emblems: [IconEmblem(Icons.explore)]),
  'leg_day': (
    accent: Color(0xFF5D4037),
    emblems: [IconEmblem(Icons.airline_seat_legroom_extra)],
  ),
  'enjoyer': (accent: Color(0xFFD81B60), emblems: [IconEmblem(Icons.favorite)]),
  'early_bird': (
    accent: Color(0xFFF9A825),
    emblems: [IconEmblem(Icons.wb_twilight)],
  ),
  'night_owl': (
    accent: Color(0xFF283593),
    emblems: [IconEmblem(Icons.bedtime)],
  ),
  'weekend': (accent: Color(0xFF6A1B9A), emblems: [IconEmblem(Icons.weekend)]),
  'express': (accent: Color(0xFFE64A19), emblems: [IconEmblem(Icons.bolt)]),
  'marathon': (
    accent: Color(0xFF00695C),
    emblems: [IconEmblem(Icons.hourglass_bottom)],
  ),
  'comeback': (accent: Color(0xFF546E7A), emblems: [IconEmblem(Icons.replay)]),
  'new_year': (
    accent: Color(0xFF7B1FA2),
    emblems: [IconEmblem(Icons.celebration)],
  ),
  'anniversary': (accent: Color(0xFFAD1457), emblems: [IconEmblem(Icons.cake)]),
  'planner': (
    accent: Color(0xFF1E88E5),
    emblems: [IconEmblem(Icons.event_available)],
  ),
  'weigh_ins': (
    accent: Color(0xFF0097A7),
    emblems: [IconEmblem(Icons.monitor_weight)],
  ),
};

const AchievementLook _fallback = (
  accent: Color(0xFF757575),
  emblems: [IconEmblem(Icons.star)],
);

AchievementLook lookOf(AchievementDef def) =>
    kAchievementLooks[def.key] ?? _fallback;

/// Metal of tier [tier] (0-based) for an achievement with [tierCount] tiers;
/// one-off badges have no tier.
BadgeTier? badgeTierOf(int tier, int tierCount) =>
    tierCount == 1 ? null : BadgeTier.values[tier];

/// The badge of [status] at [tier] (0-based). Without [tier]: the highest
/// reached tier, or the first tier as locked / secret badge.
class AchievementBadge extends StatelessWidget {
  const AchievementBadge({
    required this.status,
    this.tier,
    this.size = 72,
    super.key,
  });

  final AchievementStatus status;
  final int? tier;
  final double size;

  @override
  Widget build(BuildContext context) {
    final def = status.def;
    final look = lookOf(def);
    final shown = tier ?? (status.isUnlocked ? status.level - 1 : 0);
    final state = status.isHidden
        ? BadgeState.secret
        : (shown < status.level ? BadgeState.unlocked : BadgeState.locked);
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: AchievementBadgePainter(
          emblem: look.emblems[shown.clamp(0, look.emblems.length - 1)],
          accent: look.accent,
          tier: badgeTierOf(shown, def.tierCount),
          state: state,
        ),
      ),
    );
  }
}
