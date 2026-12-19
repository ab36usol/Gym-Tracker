import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/muscles/muscle_groups.dart';

/// Choices for the weekly training goal (0 = off).
const List<int> kWeeklyTrainingGoalOptions = [0, 1, 2, 3, 4, 5, 6, 7];

/// Choices for the weekly sets per muscle group (0 = off).
const List<int> kWeeklySetGoalOptions = [0, 6, 8, 10, 12, 15, 20];

/// Working sets per muscle group: an exercise counts fully for a group if
/// one of the group's muscles is primary, half if only secondary. (So a
/// squat counts once for "Beine", not once per leg muscle.)
Map<String, double> setsPerMuscleGroup(
  Map<int, num> setsByExercise,
  Map<int, Map<MuscleId, MuscleRole>> musclesByExercise,
) {
  final totals = {for (final g in kMuscleGroups.keys) g: 0.0};
  for (final MapEntry(key: exerciseId, value: sets) in setsByExercise.entries) {
    final muscles = musclesByExercise[exerciseId] ?? const {};
    for (final MapEntry(key: group, value: members) in kMuscleGroups.entries) {
      var share = 0.0;
      for (final m in members) {
        switch (muscles[m]) {
          case MuscleRole.primary:
            share = 1;
          case MuscleRole.secondary:
            if (share < 0.5) share = 0.5;
          case null:
            break;
        }
      }
      totals[group] = totals[group]! + sets * share;
    }
  }
  return totals;
}

/// Progress of the running week (Monday to Sunday).
class WeeklyGoalProgress {
  const WeeklyGoalProgress({
    required this.weekStart,
    required this.trainings,
    required this.trainingGoal,
    required this.trainedWeekdays,
    required this.groupSets,
    required this.setGoal,
  });

  final DateTime weekStart;

  /// Finished trainings this week.
  final int trainings;

  /// 0 = no training goal.
  final int trainingGoal;

  /// `DateTime.monday` … `DateTime.sunday` with a training (also running).
  final Set<int> trainedWeekdays;

  /// Sets per muscle group (all [kMuscleGroups], fixed order).
  final Map<String, double> groupSets;

  /// 0 = no set goal.
  final int setGoal;

  bool get hasTrainingGoal => trainingGoal > 0;
  bool get hasSetGoal => setGoal > 0;
  bool get hasAnyGoal => hasTrainingGoal || hasSetGoal;
  bool get trainingGoalReached => hasTrainingGoal && trainings >= trainingGoal;

  /// Groups that reached the set goal.
  int get groupsReached =>
      groupSets.values.where((s) => hasSetGoal && s >= setGoal).length;

  bool get setGoalReached => hasSetGoal && groupsReached == groupSets.length;

  /// Every active goal is reached.
  bool get allReached =>
      hasAnyGoal &&
      (!hasTrainingGoal || trainingGoalReached) &&
      (!hasSetGoal || setGoalReached);
}

/// [sessions] = start date and finished flag of the trainings in the week
/// of [now]; others are ignored.
WeeklyGoalProgress weeklyGoalProgress({
  required DateTime now,
  required Iterable<({DateTime date, bool finished})> sessions,
  required Map<int, num> setsByExercise,
  required Map<int, Map<MuscleId, MuscleRole>> musclesByExercise,
  required int trainingGoal,
  required int setGoal,
}) {
  final weekStart = startOfWeek(now);
  final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
  var trainings = 0;
  final days = <int>{};
  for (final s in sessions) {
    if (s.date.isBefore(weekStart) || !s.date.isBefore(weekEnd)) continue;
    days.add(s.date.weekday);
    if (s.finished) trainings++;
  }
  return WeeklyGoalProgress(
    weekStart: weekStart,
    trainings: trainings,
    trainingGoal: trainingGoal,
    trainedWeekdays: days,
    groupSets: setsPerMuscleGroup(setsByExercise, musclesByExercise),
    setGoal: setGoal,
  );
}
