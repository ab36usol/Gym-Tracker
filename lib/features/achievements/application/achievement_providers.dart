import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/achievements/achievements.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'achievement_providers.g.dart';

/// All achievements with their state, re-evaluated whenever the history
/// changes. keepAlive: the finish dialog compares against fresh values.
@Riverpod(keepAlive: true)
Stream<List<AchievementStatus>> achievements(Ref ref) {
  final clock = ref.watch(clockProvider);
  return ref
      .watch(achievementRepositoryProvider)
      .watchInput(clock.now)
      .map(evaluateAchievements);
}
