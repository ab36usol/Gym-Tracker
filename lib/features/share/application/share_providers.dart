import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/share/training_share.dart';
import 'package:gym_tracker/features/exercises/application/exercise_providers.dart';
import 'package:gym_tracker/features/plans/application/plan_providers.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'share_providers.g.dart';

/// Content of the share image of session [sessionId] (null = not found).
@riverpod
Future<TrainingShareSummary?> trainingShareSummary(
  Ref ref,
  int sessionId,
) async {
  final details = await ref.watch(sessionDetailsProvider(sessionId).future);
  if (details == null) return null;
  final exercises = await ref.watch(allExercisesProvider.future);
  final dayId = details.session.planDayId;
  final dayName = dayId == null
      ? null
      : (await ref.watch(planDayProvider(dayId).future))?.name;
  final progress = ref.read(progressRepositoryProvider);
  final now = ref.read(clockProvider).now();
  final previous = await progress.bestBeforeSession(sessionId);
  final previousOneSided = await progress.bestBeforeSession(
    sessionId,
    oneSided: true,
  );
  return summarizeTrainingForShare(
    details: details,
    now: now,
    exerciseNames: {for (final e in exercises) e.id: e.name},
    exerciseMuscles: {for (final e in exercises) e.id: e.muscles},
    previousBest: previous,
    previousBestOneSided: previousOneSided,
    planDayName: dayName,
  );
}
