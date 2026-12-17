import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/goals/weekly_goals.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

void main() {
  const squat = 1;
  const bench = 2;
  const muscles = {
    squat: {
      MuscleId.quads: MuscleRole.primary,
      MuscleId.glutes: MuscleRole.primary,
      MuscleId.hamstrings: MuscleRole.secondary,
      MuscleId.lowerBack: MuscleRole.secondary,
    },
    bench: {
      MuscleId.chest: MuscleRole.primary,
      MuscleId.triceps: MuscleRole.secondary,
    },
  };

  test('sets per group: one exercise counts once per group, '
      'secondary only = half', () {
    final sets = setsPerMuscleGroup({squat: 4, bench: 3}, muscles);
    expect(sets['Beine'], 4); // not 4 × 3 leg muscles
    expect(sets['Rücken'], 2); // lower back secondary
    expect(sets['Brust'], 3);
    expect(sets['Arme'], 1.5);
    expect(sets['Bauch'], 0);
    expect(sets.keys, hasLength(6));
  });

  test('weekly progress counts finished trainings of the week only', () {
    final now = DateTime(2026, 12, 16); // Wednesday
    final progress = weeklyGoalProgress(
      now: now,
      sessions: [
        (date: DateTime(2026, 12, 13), finished: true), // last Sunday
        (date: DateTime(2026, 12, 14), finished: true), // Monday
        (date: DateTime(2026, 12, 14), finished: true), // twice on Monday
        (date: DateTime(2026, 12, 16), finished: false), // running today
        (date: DateTime(2026, 12, 21), finished: true), // next Monday
      ],
      setsByExercise: const {bench: 10},
      musclesByExercise: muscles,
      trainingGoal: 3,
      setGoal: 10,
    );
    expect(progress.weekStart, DateTime(2026, 12, 14));
    expect(progress.trainings, 2);
    expect(progress.trainedWeekdays, {DateTime.monday, DateTime.wednesday});
    expect(progress.trainingGoalReached, isFalse);
    expect(progress.groupsReached, 1); // chest
    expect(progress.setGoalReached, isFalse);
    expect(progress.allReached, isFalse);
  });

  test('goals: off, reached', () {
    WeeklyGoalProgress make(int trainings, int goal, int setGoal) =>
        weeklyGoalProgress(
          now: DateTime(2026, 12, 16),
          sessions: [
            for (var i = 0; i < trainings; i++)
              (date: DateTime(2026, 12, 14 + i), finished: true),
          ],
          setsByExercise: const {},
          musclesByExercise: muscles,
          trainingGoal: goal,
          setGoal: setGoal,
        );
    expect(make(1, 0, 0).hasAnyGoal, isFalse);
    expect(make(1, 0, 0).allReached, isFalse);
    expect(make(3, 3, 0).trainingGoalReached, isTrue);
    expect(make(3, 3, 0).allReached, isTrue);
    // Set goal still open.
    expect(make(3, 3, 6).allReached, isFalse);
  });
}
