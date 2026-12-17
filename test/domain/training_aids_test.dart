import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/training/training_aids.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

var _id = 1;
SetEntry _set(int reps, double weight, {bool warmup = false}) => SetEntry(
  id: _id++,
  sessionId: 1,
  exerciseId: 1,
  setNumber: _id,
  reps: reps,
  weight: weight,
  isWarmup: warmup,
  completedAt: DateTime(2026, 12, 10),
);

void main() {
  group('suggestProgression', () {
    test('all reps done: one weight step more', () {
      final s = suggestProgression(
        lastSets: [_set(10, 40, warmup: true), _set(8, 80), _set(8, 80)],
        equipment: Equipment.barbell,
      )!;
      expect(s.kind, ProgressionKind.increaseWeight);
      expect((s.reps, s.weight), (8, 82.5));
      expect(s.lastWeight, 80);
    });

    test('reps dropped off: same weight, aim for all reps', () {
      final s = suggestProgression(
        lastSets: [_set(10, 60), _set(10, 60), _set(8, 60)],
        equipment: Equipment.barbell,
      )!;
      expect(s.kind, ProgressionKind.moreReps);
      expect((s.reps, s.weight), (10, 60.0));
    });

    test('plan target reps decide', () {
      final reached = suggestProgression(
        lastSets: [_set(12, 20), _set(12, 20)],
        equipment: Equipment.dumbbell,
        targetReps: 12,
      )!;
      expect(
        (reached.kind, reached.weight),
        (ProgressionKind.increaseWeight, 22.0),
      );
      final missed = suggestProgression(
        lastSets: [_set(10, 20), _set(10, 20)],
        equipment: Equipment.dumbbell,
        targetReps: 12,
      )!;
      expect((missed.kind, missed.reps), (ProgressionKind.moreReps, 12));
    });

    test('only the top weight counts (back-off sets ignored)', () {
      final s = suggestProgression(
        lastSets: [_set(5, 100), _set(5, 100), _set(8, 80)],
        equipment: Equipment.barbell,
      )!;
      expect((s.reps, s.weight), (5, 102.5));
    });

    test('bodyweight: one rep more', () {
      final s = suggestProgression(
        lastSets: [_set(8, 0), _set(10, 0)],
        equipment: Equipment.bodyweight,
      )!;
      expect((s.kind, s.reps, s.weight), (ProgressionKind.moreReps, 11, 0.0));
    });

    test('no history: no suggestion', () {
      expect(
        suggestProgression(
          lastSets: [_set(10, 40, warmup: true)],
          equipment: Equipment.barbell,
        ),
        isNull,
      );
    });
  });

  group('warmupSets', () {
    test('barbell: bar, 50 %, 70 %, 85 %', () {
      expect(warmupSets(100, Equipment.barbell), [
        (reps: 10, weight: 20.0),
        (reps: 8, weight: 50.0),
        (reps: 5, weight: 70.0),
        (reps: 3, weight: 85.0),
      ]);
    });

    test('light barbell work: duplicates and too heavy sets dropped', () {
      // 50 % of 40 = 20 = bar (dup), 70 % = 27,5, 85 % = 32,5 (rounded down).
      expect(warmupSets(40, Equipment.barbell), [
        (reps: 10, weight: 20.0),
        (reps: 5, weight: 27.5),
        (reps: 3, weight: 32.5),
      ]);
      expect(warmupSets(20, Equipment.barbell), isEmpty);
    });

    test('dumbbell: 50 % and 75 % on 2 kg steps', () {
      expect(warmupSets(30, Equipment.dumbbell), [
        (reps: 10, weight: 14.0),
        (reps: 5, weight: 22.0),
      ]);
    });

    test('bodyweight: none', () {
      expect(warmupSets(0, Equipment.bodyweight), isEmpty);
      expect(warmupSets(20, Equipment.bodyweight), isEmpty);
    });
  });

  group('plateBreakdown', () {
    test('exact load per side', () {
      final p = plateBreakdown(102.5)!;
      expect(p.perSide, [25, 15, 1.25]);
      expect(p.isExact, isTrue);
      expect(p.loadedWeight, 102.5);
    });

    test('empty bar and lighter than the bar', () {
      expect(plateBreakdown(20)!.perSide, isEmpty);
      expect(plateBreakdown(15), isNull);
    });

    test('SZ bar and weights that cannot be loaded exactly', () {
      final ez = plateBreakdown(30, barWeight: 10)!;
      expect(ez.perSide, [10]);
      final odd = plateBreakdown(21)!;
      expect(odd.perSide, isEmpty);
      expect(odd.isExact, isFalse);
      expect(odd.remainder, closeTo(0.5, 0.001));
    });
  });
}
