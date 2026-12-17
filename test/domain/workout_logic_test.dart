import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

SetEntry _set(
  int id,
  int exerciseId,
  int setNumber, {
  int reps = 10,
  double weight = 50,
  bool done = true,
  bool warmup = false,
  int position = 0,
}) => SetEntry(
  id: id,
  sessionId: 1,
  exerciseId: exerciseId,
  setNumber: setNumber,
  reps: reps,
  weight: weight,
  isWarmup: warmup,
  exercisePosition: position,
  completedAt: done ? DateTime(2026, 12, 16, 18) : null,
);

void main() {
  group('groupSetsByExercise', () {
    test('groups by exercise, ordered by position then set number', () {
      final groups = groupSetsByExercise([
        _set(5, 20, 2, position: 1),
        _set(1, 10, 1),
        _set(4, 20, 1, position: 1),
        _set(2, 10, 2, done: false),
      ]);
      expect(groups.map((g) => g.exerciseId), [10, 20]);
      expect(groups[1].sets.map((s) => s.setNumber), [1, 2]);
      expect(groups[0].completedSets, 1);
    });

    test('nextExercisePosition', () {
      expect(nextExercisePosition(const []), 0);
      final groups = groupSetsByExercise([
        _set(1, 10, 1),
        _set(2, 20, 1, position: 3),
      ]);
      expect(nextExercisePosition(groups), 4);
    });
  });

  group('prefill', () {
    final last = [
      _set(1, 10, 1, reps: 12, weight: 20, warmup: true),
      _set(2, 10, 2, reps: 10, weight: 60),
      _set(3, 10, 3, reps: 8, weight: 62.5),
    ];

    test('initialSetsFor copies last time\'s working sets', () {
      expect(initialSetsFor(last), [
        const SetValues(reps: 10, weight: 60.0),
        const SetValues(reps: 8, weight: 62.5),
      ]);
    });

    test('initialSetsFor without history gives one default set', () {
      expect(initialSetsFor(const []), [
        const SetValues(reps: kDefaultReps, weight: 0.0),
      ]);
    });

    test('nextSetValues follows last time, then repeats the last set', () {
      final working = initialSetsFor(last);
      final current = [
        _set(10, 10, 1, reps: working[0].reps, weight: working[0].weight),
      ];
      // Second set: last time's set #2 (index 1 of lastPerformance).
      expect(
        nextSetValues(current, last),
        const SetValues(reps: 10, weight: 60.0),
      );

      final three = [
        ...current,
        _set(11, 10, 2, reps: 9, weight: 65),
        _set(12, 10, 3, reps: 7, weight: 67.5),
      ];
      // Beyond last time's sets: copy the current last set.
      expect(
        nextSetValues(three, last),
        const SetValues(reps: 7, weight: 67.5),
      );
      expect(
        nextSetValues(const [], const []),
        const SetValues(reps: kDefaultReps),
      );
    });
  });

  test('sessionTotals counts only completed working sets', () {
    final totals = sessionTotals([
      _set(1, 10, 1, reps: 10, weight: 60),
      _set(2, 10, 2, reps: 8, weight: 60, done: false),
      _set(3, 20, 1, reps: 12, weight: 20, warmup: true),
      _set(4, 20, 2, reps: 10, weight: 40),
    ]);
    expect(totals.exercises, 2);
    expect(totals.completedSets, 2);
    expect(totals.openSets, 1);
    expect(totals.volume, 600 + 400);
  });

  group('RestTimer', () {
    final start = DateTime(2026, 12, 16, 18);

    test('counts down and finishes', () {
      final t = RestTimer.start(start, const Duration(seconds: 90));
      expect(t.remaining(start), const Duration(seconds: 90));
      expect(t.progress(start), 1);
      final later = start.add(const Duration(seconds: 30));
      expect(t.remaining(later), const Duration(seconds: 60));
      expect(t.progress(later), closeTo(2 / 3, 1e-9));
      expect(t.isFinished(later), isFalse);
      final end = start.add(const Duration(seconds: 95));
      expect(t.remaining(end), Duration.zero);
      expect(t.isFinished(end), isTrue);
    });

    test('adjust adds/removes time but never ends in the past', () {
      final t = RestTimer.start(start, const Duration(seconds: 90));
      expect(
        t.adjust(const Duration(seconds: 15), start).remaining(start),
        const Duration(seconds: 105),
      );
      final shortened = t.adjust(const Duration(seconds: -200), start);
      expect(shortened.remaining(start), Duration.zero);
      expect(shortened.total, Duration.zero);
    });
  });

  group('restNotificationTime', () {
    final now = DateTime(2026, 12, 17, 18);
    final timer = RestTimer.start(now, const Duration(seconds: 90));

    test('end of a running rest', () {
      expect(
        restNotificationTime(timer, now, enabled: true),
        now.add(const Duration(seconds: 90)),
      );
    });

    test('nothing without timer, after the end or when switched off', () {
      expect(restNotificationTime(null, now, enabled: true), isNull);
      expect(restNotificationTime(timer, timer.endsAt, enabled: true), isNull);
      expect(restNotificationTime(timer, now, enabled: false), isNull);
    });
  });
}
