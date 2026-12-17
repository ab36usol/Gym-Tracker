import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/plans/plan_logic.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

PlanExercise _target({
  int sets = 3,
  int? reps,
  double? weight,
  int rest = 90,
}) => PlanExercise(
  id: 1,
  planDayId: 1,
  exerciseId: 1,
  position: 0,
  targetSets: sets,
  targetReps: reps,
  targetWeight: weight,
  restSeconds: rest,
);

SetEntry _last(int n, int reps, double weight, {bool warmup = false}) =>
    SetEntry(
      id: n,
      sessionId: 1,
      exerciseId: 1,
      setNumber: n,
      reps: reps,
      weight: weight,
      isWarmup: warmup,
    );

void main() {
  group('reorderList', () {
    const items = ['a', 'b', 'c', 'd'];

    test('moves down to the final index', () {
      expect(reorderList(items, 0, 2), ['b', 'c', 'a', 'd']);
      expect(reorderList(items, 0, 3), ['b', 'c', 'd', 'a']);
    });

    test('moves up', () {
      expect(reorderList(items, 3, 0), ['d', 'a', 'b', 'c']);
      expect(reorderList(items, 2, 1), ['a', 'c', 'b', 'd']);
    });

    test('same index and out-of-range target', () {
      expect(reorderList(items, 1, 1), items);
      expect(reorderList(items, 0, 99), ['b', 'c', 'd', 'a']);
    });

    test('does not modify the input', () {
      final input = [1, 2, 3];
      reorderList(input, 0, 2);
      expect(input, [1, 2, 3]);
    });
  });

  group('planPrefill', () {
    test('uses plan targets when set', () {
      final sets = planPrefill(_target(sets: 3, reps: 8, weight: 80), [
        _last(1, 10, 60),
      ]);
      expect(sets, List.filled(3, const SetValues(reps: 8, weight: 80.0)));
    });

    test('falls back to last time per set, then last set', () {
      final sets = planPrefill(_target(sets: 3), [
        _last(1, 5, 20, warmup: true),
        _last(2, 10, 60),
        _last(3, 8, 62.5),
      ]);
      expect(sets, [
        const SetValues(reps: 10, weight: 60.0),
        const SetValues(reps: 8, weight: 62.5),
        const SetValues(reps: 8, weight: 62.5),
      ]);
    });

    test('mixes target reps with last weights', () {
      final sets = planPrefill(_target(sets: 2, reps: 12), [_last(1, 10, 40)]);
      expect(sets, [
        const SetValues(reps: 12, weight: 40.0),
        const SetValues(reps: 12, weight: 40.0),
      ]);
    });

    test('no history and no targets -> defaults', () {
      expect(planPrefill(_target(sets: 2), const []), [
        const SetValues(reps: kDefaultReps, weight: 0.0),
        const SetValues(reps: kDefaultReps, weight: 0.0),
      ]);
    });
  });

  group('describeTarget', () {
    String d(PlanExercise t) => describeTarget(t, formatWeight: formatWeight);

    test('full target', () {
      expect(
        d(_target(reps: 10, weight: 62.5, rest: 120)),
        '3 × 10 · 62,5 kg · Pause 2:00',
      );
    });

    test('only sets', () {
      expect(d(_target()), '3 Sätze · Pause 1:30');
      expect(d(_target(sets: 1, rest: 45)), '1 Satz · Pause 0:45');
    });
  });
}
