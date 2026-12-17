import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/calculations/records.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/share/training_share.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

final _start = DateTime(2026, 12, 16, 17);
var _nextId = 1;

SetEntry _set(
  int exerciseId,
  int reps,
  double weight, {
  bool warmup = false,
  bool completed = true,
  int position = 0,
}) => SetEntry(
  id: _nextId++,
  sessionId: 1,
  exerciseId: exerciseId,
  setNumber: _nextId,
  reps: reps,
  weight: weight,
  isWarmup: warmup,
  completedAt: completed ? _start : null,
  exercisePosition: position,
);

WorkoutSessionDetails _details(List<SetEntry> sets) => WorkoutSessionDetails(
  session: WorkoutSession(
    id: 1,
    date: DateTime(2026, 12, 16),
    startedAt: _start,
    endedAt: _start.add(const Duration(minutes: 64)),
  ),
  sets: sets,
);

void main() {
  const names = {1: 'Bankdrücken', 2: 'Klimmzüge', 3: 'Seitheben'};
  const muscles = {
    1: {MuscleId.chest: MuscleRole.primary},
    2: {MuscleId.lats: MuscleRole.primary},
    3: {MuscleId.sideDelts: MuscleRole.primary},
  };

  group('bestSetOf', () {
    test('highest estimated 1RM wins, not the heaviest weight', () {
      final best = bestSetOf([_set(1, 3, 90), _set(1, 10, 80)]);
      // 90 × 1,1 = 99 < 80 × 1,33 = 106,7
      expect((best.reps, best.weight), (10, 80.0));
    });

    test('bodyweight sets: most reps', () {
      final best = bestSetOf([_set(2, 8, 0), _set(2, 12, 0), _set(2, 10, 0)]);
      expect(best.reps, 12);
    });
  });

  group('sessionRecords', () {
    const previous = PreviousBest(maxWeight: 85, bestOneRepMax: 105);

    test('no history: no records', () {
      expect(sessionRecords([_set(1, 5, 100)], null), isEmpty);
    });

    test('heaviest set and strongest set are checked separately', () {
      final records = sessionRecords([
        _set(1, 2, 90), // weight record, 1RM 96
        _set(1, 10, 80), // 1RM 106,7 record
      ], previous);
      expect(records.map((r) => (r.kind, r.value.round())), [
        (RecordKind.weight, 90),
        (RecordKind.oneRepMax, 107),
      ]);
    });

    test('nothing beaten: no record', () {
      expect(sessionRecords([_set(1, 8, 75)], previous), isEmpty);
    });
  });

  group('summarizeTrainingForShare', () {
    test('totals, exercises in order, warm-ups and open sets left out', () {
      final summary = summarizeTrainingForShare(
        details: _details([
          _set(1, 10, 40, warmup: true),
          _set(1, 8, 80),
          _set(1, 8, 80),
          _set(1, 8, 90, completed: false),
          _set(2, 10, 0, position: 1),
          _set(3, 12, 10, completed: false, position: 2),
        ]),
        now: _start.add(const Duration(hours: 3)),
        exerciseNames: names,
        exerciseMuscles: muscles,
        previousBest: const {
          1: PreviousBest(maxWeight: 77.5, bestOneRepMax: 102),
        },
        planDayName: 'Push',
      );
      expect(summary.title, 'Push');
      expect(summary.duration, const Duration(minutes: 64));
      expect(summary.workingSets, 3);
      expect(summary.volume, 1280);
      expect(summary.exercises.map((e) => e.name), [
        'Bankdrücken',
        'Klimmzüge',
      ]);
      expect(summary.exercises.first.workingSets, 2);
      expect(summary.records.single.exerciseName, 'Bankdrücken');
      expect(summary.records.single.record.kind, RecordKind.weight);
      expect(summary.musclesByExercise.keys, [1, 2]);
      expect(summary.hiddenExercises, 0);
    });

    test('free training title and long lists are shortened', () {
      final sets = [
        for (var i = 0; i < kShareMaxExercises + 2; i++)
          _set(100 + i, 10, 20, position: i),
      ];
      final summary = summarizeTrainingForShare(
        details: _details(sets),
        now: _start,
        exerciseNames: const {},
        exerciseMuscles: const {},
        previousBest: const {},
      );
      expect(summary.title, 'Training');
      expect(summary.shownExercises, hasLength(kShareMaxExercises));
      expect(summary.hiddenExercises, 2);
      expect(summary.records, isEmpty);
    });
  });

  test('records are grouped per exercise', () {
    final summary = summarizeTrainingForShare(
      details: _details([
        _set(1, 2, 90),
        _set(1, 10, 80),
        _set(3, 12, 12, position: 1),
      ]),
      now: _start,
      exerciseNames: names,
      exerciseMuscles: muscles,
      previousBest: const {
        1: PreviousBest(maxWeight: 85, bestOneRepMax: 105),
        3: PreviousBest(maxWeight: 10, bestOneRepMax: 20),
      },
    );
    expect(summary.records, hasLength(3));
    expect(summary.recordLines.map((l) => (l.$1, l.$2.length)), [
      ('Bankdrücken', 2),
      ('Seitheben', 1),
    ]);
  });
}
