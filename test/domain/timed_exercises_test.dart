import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/data/seed/seed_exercises.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/calculations/records.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/plans/plan_logic.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/domain/share/training_share.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

SetEntry _timed(
  int id, {
  required int seconds,
  int? meters,
  bool warmup = false,
}) => SetEntry(
  id: id,
  sessionId: 1,
  exerciseId: 1,
  setNumber: id,
  reps: 0,
  weight: 0,
  isWarmup: warmup,
  durationSeconds: seconds,
  distanceMeters: meters,
  completedAt: DateTime(2026, 12, 16, 18),
);

void main() {
  group('ExerciseTracking', () {
    test('names are stable (stored in the database)', () {
      expect(ExerciseTracking.values.map((t) => t.name), [
        'weightReps',
        'duration',
        'cardio',
      ]);
      expect(ExerciseTracking.tryParse('cardio'), ExerciseTracking.cardio);
      expect(ExerciseTracking.tryParse('swimming'), isNull);
    });

    test('isTimed / hasDistance', () {
      expect(ExerciseTracking.weightReps.isTimed, isFalse);
      expect(ExerciseTracking.duration.isTimed, isTrue);
      expect(ExerciseTracking.duration.hasDistance, isFalse);
      expect(ExerciseTracking.cardio.hasDistance, isTrue);
    });
  });

  group('duration format/parse', () {
    test('formatSetDuration', () {
      expect(formatSetDuration(45), '0:45 min');
      expect(formatSetDuration(90), '1:30 min');
      expect(formatSetDuration(20 * 60), '20:00 min');
      expect(formatSetDuration(3900), '1:05:00 h');
      expect(formatSetDuration(-3), '0:00 min');
      expect(formatDurationInput(90), '1:30');
      expect(formatDurationInput(3900), '1:05:00');
    });

    test('parseDurationInput: min:s, h:min:s and plain numbers', () {
      const sec = Duration(seconds: 1);
      const min = Duration(minutes: 1);
      expect(parseDurationInput('1:30', plainUnit: sec), 90);
      expect(parseDurationInput(' 0:45 ', plainUnit: sec), 45);
      expect(parseDurationInput('1:05:00', plainUnit: sec), 3900);
      expect(parseDurationInput('45', plainUnit: sec), 45);
      expect(parseDurationInput('25', plainUnit: min), 1500);
      expect(parseDurationInput('', plainUnit: sec), isNull);
      expect(parseDurationInput('1:75', plainUnit: sec), isNull);
      expect(parseDurationInput('a:10', plainUnit: sec), isNull);
      expect(parseDurationInput('1:2:3:4', plainUnit: sec), isNull);
      expect(parseDurationInput('1:', plainUnit: sec), isNull);
    });

    test('plain numbers: seconds for holds, minutes for cardio', () {
      expect(plainDurationUnit(ExerciseTracking.duration).inSeconds, 1);
      expect(plainDurationUnit(ExerciseTracking.cardio).inSeconds, 60);
    });
  });

  group('distance format/parse', () {
    test('formatDistance', () {
      expect(formatDistance(5000), '5 km');
      expect(formatDistance(5250), '5,25 km');
      expect(formatDistance(5200), '5,2 km');
      expect(formatDistance(400), '0,4 km');
      expect(formatDistance(5204), '5,2 km');
    });

    test('parseDistanceInput', () {
      expect(parseDistanceInput('5,2'), 5200);
      expect(parseDistanceInput('5.25'), 5250);
      expect(parseDistanceInput(' 10 '), 10000);
      expect(parseDistanceInput(''), isNull);
      expect(parseDistanceInput('-1'), isNull);
      expect(parseDistanceInput('2000'), isNull);
      expect(parseDistanceInput('x'), isNull);
    });

    test('formatPace', () {
      expect(formatPace(27 * 60 + 30, 5000), '5:30 min/km');
      expect(formatPace(600, null), isNull);
      expect(formatPace(600, 0), isNull);
    });

    test('formatSetEntry shows duration and distance', () {
      expect(formatSetEntry(_timed(1, seconds: 45)), '0:45 min');
      expect(
        formatSetEntry(_timed(1, seconds: 1500, meters: 5200)),
        '25:00 min · 5,2 km',
      );
      expect(
        formatSetEntry(
          const SetEntry(
            id: 1,
            sessionId: 1,
            exerciseId: 1,
            setNumber: 1,
            reps: 8,
            weight: 60,
          ),
        ),
        '8 × 60 kg',
      );
    });
  });

  group('prefill', () {
    test('timed exercise without history: default duration', () {
      expect(initialSetsFor(const [], tracking: ExerciseTracking.duration), [
        const SetValues(durationSeconds: 30),
      ]);
      expect(initialSetsFor(const [], tracking: ExerciseTracking.cardio), [
        const SetValues(durationSeconds: 1200),
      ]);
    });

    test('copies last time\'s duration and distance', () {
      final last = [
        _timed(1, seconds: 60, warmup: true),
        _timed(2, seconds: 1500, meters: 5000),
      ];
      expect(initialSetsFor(last, tracking: ExerciseTracking.cardio), [
        const SetValues(durationSeconds: 1500, distanceMeters: 5000),
      ]);
      // Holds never get a distance.
      expect(initialSetsFor(last, tracking: ExerciseTracking.duration), [
        const SetValues(durationSeconds: 1500),
      ]);
    });

    test('old plank sets without duration fall back to the default', () {
      final legacy = [
        const SetEntry(
          id: 1,
          sessionId: 1,
          exerciseId: 1,
          setNumber: 1,
          reps: 45,
          weight: 0,
        ),
      ];
      expect(initialSetsFor(legacy, tracking: ExerciseTracking.duration), [
        const SetValues(durationSeconds: 30),
      ]);
    });

    test('nextSetValues repeats the current last timed set', () {
      expect(
        nextSetValues(
          [_timed(1, seconds: 50)],
          const [],
          tracking: ExerciseTracking.duration,
        ),
        const SetValues(durationSeconds: 50),
      );
    });

    test('planPrefill: target duration, otherwise last time', () {
      const target = PlanExercise(
        id: 1,
        planDayId: 1,
        exerciseId: 1,
        position: 0,
        targetSets: 2,
        targetDurationSeconds: 60,
      );
      expect(
        planPrefill(target, const [], tracking: ExerciseTracking.duration),
        List.filled(2, const SetValues(durationSeconds: 60)),
      );
      expect(
        planPrefill(target.copyWith(targetDurationSeconds: null), [
          _timed(1, seconds: 1800, meters: 6000),
        ], tracking: ExerciseTracking.cardio),
        List.filled(
          2,
          const SetValues(durationSeconds: 1800, distanceMeters: 6000),
        ),
      );
    });

    test('describeTarget for timed exercises', () {
      const target = PlanExercise(
        id: 1,
        planDayId: 1,
        exerciseId: 1,
        position: 0,
        targetReps: 10,
        targetWeight: 20,
        restSeconds: 60,
        targetDurationSeconds: 45,
      );
      expect(
        describeTarget(
          target,
          formatWeight: formatWeight,
          tracking: ExerciseTracking.duration,
        ),
        '3 × 0:45 min · Pause 1:00',
      );
      expect(
        describeTarget(
          target.copyWith(targetDurationSeconds: null),
          formatWeight: formatWeight,
          tracking: ExerciseTracking.cardio,
        ),
        '3 Sätze · Pause 1:00',
      );
    });
  });

  test('SetStopwatch counts whole seconds, never negative', () {
    final watch = SetStopwatch(setId: 1, startedAt: DateTime(2026, 12, 16, 18));
    expect(watch.elapsedSeconds(DateTime(2026, 12, 16, 18, 0, 45, 900)), 45);
    expect(watch.elapsedSeconds(DateTime(2026, 12, 16, 17, 59)), 0);
  });

  group('records', () {
    const previous = PreviousBest(
      maxWeight: 0,
      bestOneRepMax: 0,
      maxDurationSeconds: 60,
      maxDistanceMeters: 5000,
    );

    test('longer and farther sets are records', () {
      expect(
        newTimedRecords(
          durationSeconds: 75,
          distanceMeters: 5500,
          previous: previous,
        ),
        const [
          SetRecord(kind: RecordKind.duration, value: 75, previous: 60),
          SetRecord(kind: RecordKind.distance, value: 5500, previous: 5000),
        ],
      );
    });

    test('ties, first sets and never-logged distances are no records', () {
      expect(
        newTimedRecords(
          durationSeconds: 60,
          distanceMeters: 5000,
          previous: previous,
        ),
        isEmpty,
      );
      expect(
        newTimedRecords(durationSeconds: 90, distanceMeters: 1, previous: null),
        isEmpty,
      );
      expect(
        newTimedRecords(
          durationSeconds: 30,
          distanceMeters: 800,
          previous: const PreviousBest(
            maxWeight: 0,
            bestOneRepMax: 0,
            maxDurationSeconds: 60,
          ),
        ),
        isEmpty,
      );
    });

    test('share: best timed set and session records', () {
      final sets = [
        _timed(1, seconds: 1200, meters: 4000),
        _timed(2, seconds: 900, meters: 4500),
        _timed(3, seconds: 1300),
      ];
      expect(bestSetOf(sets).id, 2);
      expect(sessionRecords(sets, previous), const [
        SetRecord(kind: RecordKind.duration, value: 1300, previous: 60),
      ]);
    });
  });

  group('progress', () {
    SessionExerciseSummary summary(int day, int maxSec, int sumSec, int m) =>
        SessionExerciseSummary(
          sessionId: day,
          date: DateTime(2026, 12, day),
          maxWeight: 0,
          bestEstimatedOneRepMax: 0,
          volume: 0,
          workingSets: 1,
          maxDurationSeconds: maxSec,
          totalDurationSeconds: sumSec,
          maxDistanceMeters: m,
          totalDistanceMeters: m,
        );

    test('weekly aggregation: max of best values, sum of totals', () {
      // 14. and 16.12.2026 are in the same week.
      final weeks = aggregateWeekly([
        summary(14, 1200, 1200, 4000),
        summary(16, 1500, 1800, 5000),
      ]);
      expect(weeks, hasLength(1));
      expect(weeks.single.maxDurationSeconds, 1500);
      expect(weeks.single.totalDurationSeconds, 3000);
      expect(weeks.single.maxDistanceMeters, 5000);
      expect(weeks.single.totalDistanceMeters, 9000);
      expect(ProgressMetric.totalDistance.of(weeks.single), 9000);
      expect(ProgressMetric.longestDuration.of(weeks.single), 1500);
    });

    test('metrics per tracking (first = default)', () {
      expect(
        ProgressMetric.forTracking(ExerciseTracking.weightReps).first,
        ProgressMetric.oneRepMax,
      );
      expect(ProgressMetric.forTracking(ExerciseTracking.duration), [
        ProgressMetric.longestDuration,
        ProgressMetric.totalDuration,
      ]);
      expect(
        ProgressMetric.forTracking(ExerciseTracking.cardio),
        contains(ProgressMetric.farthestDistance),
      );
    });

    test('personal records: longest duration and farthest distance', () {
      final records = personalRecords([
        summary(14, 1500, 1500, 4000),
        summary(16, 1200, 1200, 6000),
      ]);
      expect(records.longestDuration?.sessionId, 14);
      expect(records.farthestDistance?.sessionId, 16);
      expect(records.heaviestWeight, isNull);
    });
  });

  group('seed', () {
    test('tracking is parsed; default weight × reps', () {
      final seeds = parseSeedExercises('''
{"exercises": [
  {"key": "a", "name": "A", "equipment": "other", "primary": ["abs"]},
  {"key": "b", "name": "B", "equipment": "other", "tracking": "cardio",
   "primary": ["quads"]}
]}''');
      expect(seeds.map((s) => s.tracking), [
        ExerciseTracking.weightReps,
        ExerciseTracking.cardio,
      ]);
    });

    test('unknown tracking fails loudly', () {
      expect(
        () => parseSeedExercises(
          '{"exercises": [{"key": "a", "name": "A", "equipment": "other", '
          '"tracking": "swim", "primary": ["abs"]}]}',
        ),
        throwsFormatException,
      );
    });
  });
}
