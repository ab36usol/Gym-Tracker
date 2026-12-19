import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:gym_tracker/domain/training/effort.dart';
import 'package:gym_tracker/domain/training/training_aids.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:gym_tracker/features/workout/presentation/training_advice_list.dart';

SetEntry _set(
  int reps,
  double weight, {
  SetEffort? effort,
  TrainedSide? side,
  int number = 1,
}) => SetEntry(
  id: number,
  sessionId: 1,
  exerciseId: 1,
  setNumber: number,
  reps: reps,
  weight: weight,
  rpe: effort?.rpe,
  side: side,
  completedAt: DateTime(2026, 12, 16),
);

void main() {
  group('effort', () {
    test('every smiley survives storing it as RPE', () {
      for (final e in SetEffort.values) {
        expect(effortOfRpe(e.rpe), e);
        expect(kRpeOptions, contains(e.rpe));
      }
      expect(effortOfRpe(null), isNull);
      expect(effortOfRpe(6), SetEffort.easy);
      expect(effortOfRpe(9), SetEffort.medium);
      expect(effortOfRpe(9.5), SetEffort.hard);
    });
  });

  group('adviceAfterTraining', () {
    ProgressionSuggestion? advise(
      List<SetEntry> sets, {
      int? target = 8,
      Equipment equipment = Equipment.barbell,
      List<SetEntry> previous = const [],
    }) => adviceAfterTraining(
      sets: sets,
      equipment: equipment,
      targetReps: target,
      previousSets: previous,
    );

    test('no rating, no advice', () {
      expect(advise([_set(8, 60)]), isNull);
    });

    test('goal reached and easy: more weight', () {
      final a = advise([
        _set(8, 60, effort: SetEffort.easy),
        _set(8, 60, effort: SetEffort.easy),
      ])!;
      expect(a.kind, ProgressionKind.increaseWeight);
      expect(a.weight, 62.5);
      expect(adviceText(a), 'War leicht: nächstes Mal 62,5 kg statt 60 kg.');
    });

    test('goal reached, but medium or hard: keep the weight', () {
      for (final e in [SetEffort.medium, SetEffort.hard]) {
        final a = advise([
          _set(8, 60, effort: SetEffort.easy),
          _set(8, 60, effort: e),
        ])!;
        expect(a.kind, ProgressionKind.keepWeight);
        expect(a.weight, 60);
      }
    });

    test('clearly missed and hard: less weight', () {
      final a = advise([_set(5, 60, effort: SetEffort.hard)])!;
      expect(a.kind, ProgressionKind.decreaseWeight);
      expect(a.weight, 57.5);
      expect(
        adviceText(a),
        'Nur 5 von 8 Wdh. geschafft: nächstes Mal 57,5 kg statt 60 kg.',
      );
    });

    test('one rep short or not hard: same weight, aim for the reps', () {
      expect(
        advise([_set(7, 60, effort: SetEffort.hard)])!.kind,
        ProgressionKind.moreReps,
      );
      expect(
        advise([_set(5, 60, effort: SetEffort.medium)])!.kind,
        ProgressionKind.moreReps,
      );
    });

    test('never below one weight step', () {
      final a = advise([
        _set(3, 5, effort: SetEffort.hard),
      ], equipment: Equipment.machine)!;
      expect(a.kind, ProgressionKind.moreReps);
      expect(a.weight, 5);
    });

    test('without a plan the goal comes from the training before', () {
      final sets = [_set(5, 60, effort: SetEffort.hard)];
      expect(
        advise(sets, target: null, previous: [_set(8, 60)])!.kind,
        ProgressionKind.decreaseWeight,
      );
      // A much lighter training is no fair goal.
      expect(
        advise(sets, target: null, previous: [_set(15, 40)])!.kind,
        ProgressionKind.keepWeight,
      );
      expect(advise(sets, target: null)!.kind, ProgressionKind.keepWeight);
    });

    test('bodyweight: reps instead of weight', () {
      final easy = advise([
        _set(10, 0, effort: SetEffort.easy),
      ], equipment: Equipment.bodyweight)!;
      expect((easy.kind, easy.reps), (ProgressionKind.moreReps, 11));
      final hard = advise([
        _set(10, 0, effort: SetEffort.hard),
      ], equipment: Equipment.bodyweight)!;
      expect((hard.kind, hard.reps), (ProgressionKind.keepWeight, 10));
    });

    test('suggestProgression ignores ratings unless asked', () {
      final s = suggestProgression(
        lastSets: [_set(8, 60, effort: SetEffort.hard)],
        equipment: Equipment.barbell,
      )!;
      expect(s.kind, ProgressionKind.increaseWeight);
    });
  });

  group('one-sided sets', () {
    test('cycle and display', () {
      expect(nextSide(null), TrainedSide.left);
      expect(nextSide(TrainedSide.left), TrainedSide.right);
      expect(nextSide(TrainedSide.right), isNull);
      expect(
        formatSetEntry(_set(10, 20, side: TrainedSide.left)),
        '10 × 20 kg (L)',
      );
    });

    test('new sets follow the current side, not the one of last time', () {
      final values = nextSetValues(
        [_set(10, 20, side: TrainedSide.right)],
        [_set(10, 40), _set(8, 40, number: 2)],
      );
      expect(values.side, TrainedSide.right);
      expect(values.reps, 8);
    });

    test('oneSidedMuscles: both halves trained = not one-sided', () {
      const muscles = {
        1: {MuscleId.biceps: MuscleRole.primary},
        2: {
          MuscleId.biceps: MuscleRole.secondary,
          MuscleId.lats: MuscleRole.primary,
        },
      };
      expect(
        oneSidedMuscles(muscles, {
          1: {TrainedSide.left},
          2: {TrainedSide.left},
        }),
        {MuscleId.biceps: TrainedSide.left, MuscleId.lats: TrainedSide.left},
      );
      expect(
        oneSidedMuscles(muscles, {
          1: {TrainedSide.left},
          2: {null},
        }),
        isEmpty,
      );
      expect(
        oneSidedMuscles(muscles, {
          1: {TrainedSide.left, TrainedSide.right},
          2: {TrainedSide.left},
        }),
        {MuscleId.lats: TrainedSide.left},
      );
    });
  });

  test('extras: defaults and storage round trip', () {
    const p = UserPreferences();
    expect(
      (p.setEffort, p.trainingAdvice, p.oppositeExercise, p.oneSided),
      (true, true, true, false),
    );
    const changed = UserPreferences(
      setEffort: false,
      trainingAdvice: false,
      oppositeExercise: false,
      oneSided: true,
    );
    expect(UserPreferences.fromStorage(changed.toStorage()), changed);
  });
}
