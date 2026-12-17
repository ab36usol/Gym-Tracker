import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/recovery/recovery.dart';

void main() {
  final now = DateTime(2026, 12, 16, 18);
  const bench = 1; // chest primary, triceps + front delts secondary
  const curl = 2; // biceps primary
  const muscles = {
    bench: {
      MuscleId.chest: MuscleRole.primary,
      MuscleId.triceps: MuscleRole.secondary,
      MuscleId.frontDelts: MuscleRole.secondary,
    },
    curl: {MuscleId.biceps: MuscleRole.primary},
  };

  MuscleRecovery of(List<MuscleRecovery> list, MuscleId m) =>
      list.singleWhere((r) => r.muscle == m);

  test('large muscles recover in 72 h, small ones in 48 h', () {
    expect(recoveryHoursOf(MuscleId.chest), 72);
    expect(recoveryHoursOf(MuscleId.quads), 72);
    expect(recoveryHoursOf(MuscleId.biceps), 48);
    expect(recoveryHoursOf(MuscleId.calves), 48);
  });

  test('fatigue right after training: 6 sets = fully tired, '
      'secondary counts half', () {
    final list = muscleRecovery(
      [ExerciseLoad(exerciseId: bench, at: now, sets: 6)],
      muscles,
      now: now,
    );
    expect(of(list, MuscleId.chest).fatigue, 1);
    expect(of(list, MuscleId.chest).state, RecoveryState.tired);
    expect(of(list, MuscleId.triceps).fatigue, closeTo(0.5, 1e-9));
    expect(of(list, MuscleId.triceps).state, RecoveryState.recovering);
    // Most tired first.
    expect(list.first.muscle, MuscleId.chest);
  });

  test('fatigue fades linearly and is gone after the recovery time', () {
    final load = ExerciseLoad(
      exerciseId: bench,
      at: now.subtract(const Duration(hours: 36)),
      sets: 6,
    );
    final list = muscleRecovery([load], muscles, now: now);
    // Chest: 72 h → half way.
    expect(of(list, MuscleId.chest).fatigue, closeTo(0.5, 1e-9));
    // Triceps: 0.5 initially, 48 h → a quarter left.
    expect(of(list, MuscleId.triceps).fatigue, closeTo(0.125, 1e-9));
    expect(of(list, MuscleId.triceps).state, RecoveryState.recovered);
    expect(of(list, MuscleId.triceps).readyAt, isNull);

    final later = muscleRecovery(
      [load],
      muscles,
      now: now.add(const Duration(hours: 36)),
    );
    expect(later, isEmpty);
  });

  test('readyAt = when the fatigue drops below the threshold', () {
    final list = muscleRecovery(
      [ExerciseLoad(exerciseId: bench, at: now, sets: 6)],
      muscles,
      now: now,
    );
    // 1.0 → 0.25 after 75 % of 72 h = 54 h; ready = first 15-minute
    // step below the threshold.
    expect(
      of(list, MuscleId.chest).readyAt,
      now.add(const Duration(hours: 54, minutes: 15)),
    );
  });

  test('several loads add up (capped at 1), few sets tire less', () {
    final list = muscleRecovery(
      [
        ExerciseLoad(exerciseId: curl, at: now, sets: 3),
        ExerciseLoad(
          exerciseId: curl,
          at: now.subtract(const Duration(hours: 24)),
          sets: 3,
        ),
      ],
      muscles,
      now: now,
    );
    // 0.5 + 0.5 × (1 − 24/48) = 0.75
    expect(of(list, MuscleId.biceps).fatigue, closeTo(0.75, 1e-9));
  });

  test('loads a few minutes after "now" (rounded clock) count as now', () {
    final list = muscleRecovery(
      [
        ExerciseLoad(
          exerciseId: curl,
          at: now.add(const Duration(minutes: 5)),
          sets: 6,
        ),
      ],
      muscles,
      now: now,
    );
    expect(of(list, MuscleId.biceps).fatigue, 1);
  });

  test('groups take their most tired muscle and latest ready time', () {
    final groups = groupRecovery(
      muscleRecovery(
        [ExerciseLoad(exerciseId: bench, at: now, sets: 6)],
        muscles,
        now: now,
      ),
    );
    expect(groups.map((g) => g.group), [
      'Brust',
      'Rücken',
      'Schultern',
      'Arme',
      'Beine',
      'Bauch',
    ]);
    final chest = groups.first;
    expect(chest.fatigue, 1);
    expect(chest.readyAt, now.add(const Duration(hours: 54, minutes: 15)));
    final arms = groups.singleWhere((g) => g.group == 'Arme');
    expect(arms.fatigue, closeTo(0.5, 1e-9));
    expect(groups.singleWhere((g) => g.group == 'Beine').fatigue, 0);
    expect(
      groups.singleWhere((g) => g.group == 'Beine').state,
      RecoveryState.recovered,
    );
  });
}
