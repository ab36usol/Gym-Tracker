import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';

SessionExerciseSummary _summary(
  int id,
  DateTime date, {
  double maxWeight = 0,
  double e1rm = 0,
  double volume = 0,
  int sets = 3,
}) => SessionExerciseSummary(
  sessionId: id,
  date: date,
  maxWeight: maxWeight,
  bestEstimatedOneRepMax: e1rm,
  volume: volume,
  workingSets: sets,
);

void main() {
  group('summarizeSession', () {
    test('computes max weight, best e1RM, volume and set count', () {
      final s = summarizeSession(
        sessionId: 7,
        date: DateTime(2026, 12, 16, 18, 30),
        sets: [
          (reps: 10, weight: 60.0), // e1RM 80
          (reps: 5, weight: 70.0), // e1RM 81.67
          (reps: 8, weight: 65.0), // e1RM 82.33
        ],
      );
      expect(s.sessionId, 7);
      expect(s.date, DateTime(2026, 12, 16));
      expect(s.maxWeight, 70);
      expect(s.bestEstimatedOneRepMax, closeTo(65 * (1 + 8 / 30), 1e-9));
      expect(s.volume, 600 + 350 + 520);
      expect(s.workingSets, 3);
    });

    test('empty set list gives zeros', () {
      final s = summarizeSession(
        sessionId: 1,
        date: DateTime(2026),
        sets: const [],
      );
      expect(s.maxWeight, 0);
      expect(s.bestEstimatedOneRepMax, 0);
      expect(s.volume, 0);
      expect(s.workingSets, 0);
    });
  });

  group('aggregateWeekly', () {
    test('groups by ISO week (Mon–Sun) and sorts ascending', () {
      final weeks = aggregateWeekly([
        // week of Mon 2026-12-14
        _summary(
          3,
          DateTime(2026, 12, 20),
          maxWeight: 80,
          e1rm: 90,
          volume: 1000,
        ), // Sun
        _summary(
          2,
          DateTime(2026, 12, 14),
          maxWeight: 85,
          e1rm: 88,
          volume: 500,
        ), // Mon
        // previous week (Mon 2026-12-07)
        _summary(
          1,
          DateTime(2026, 12, 9),
          maxWeight: 75,
          e1rm: 85,
          volume: 700,
        ),
      ]);

      expect(weeks, hasLength(2));
      expect(weeks[0].weekStart, DateTime(2026, 12, 7));
      expect(weeks[0].sessions, 1);

      final w = weeks[1];
      expect(w.weekStart, DateTime(2026, 12, 14));
      expect(w.maxWeight, 85); // max
      expect(w.bestEstimatedOneRepMax, 90); // max
      expect(w.volume, 1500); // sum
      expect(w.sessions, 2);
      expect(w.workingSets, 6);
    });

    test('empty input -> empty output', () {
      expect(aggregateWeekly(const []), isEmpty);
    });

    test('works across year boundary', () {
      final weeks = aggregateWeekly([
        _summary(1, DateTime(2026, 12, 31), volume: 1), // Thu
        _summary(2, DateTime(2027, 1, 3), volume: 2), // Sun, same ISO week
      ]);
      expect(weeks, hasLength(1));
      expect(weeks.single.weekStart, DateTime(2026, 12, 28));
      expect(weeks.single.volume, 3);
    });
  });

  group('personalRecords', () {
    test('finds the best session per metric', () {
      final a = _summary(
        1,
        DateTime(2026, 1, 1),
        maxWeight: 100,
        e1rm: 110,
        volume: 3000,
      );
      final b = _summary(
        2,
        DateTime(2026, 2, 1),
        maxWeight: 90,
        e1rm: 120,
        volume: 2000,
      );
      final c = _summary(
        3,
        DateTime(2026, 3, 1),
        maxWeight: 95,
        e1rm: 100,
        volume: 4000,
      );
      final r = personalRecords([c, a, b]);
      expect(r.heaviestWeight, a);
      expect(r.bestEstimatedOneRepMax, b);
      expect(r.highestVolume, c);
    });

    test('ties go to the earliest session', () {
      final first = _summary(1, DateTime(2026, 1, 1), maxWeight: 100);
      final later = _summary(2, DateTime(2026, 5, 1), maxWeight: 100);
      expect(personalRecords([later, first]).heaviestWeight, first);
    });

    test('no data / only zero values -> no records', () {
      expect(personalRecords(const []).heaviestWeight, isNull);
      final bodyweight = _summary(1, DateTime(2026));
      expect(personalRecords([bodyweight]).heaviestWeight, isNull);
    });
  });

  group('ProgressRange.since', () {
    final now = DateTime(2026, 12, 16, 15, 45);

    test('computes the start day', () {
      expect(ProgressRange.fourWeeks.since(now), DateTime(2026, 11, 18));
      expect(ProgressRange.threeMonths.since(now), DateTime(2026, 9, 16));
      expect(ProgressRange.oneYear.since(now), DateTime(2025, 12, 16));
      expect(ProgressRange.all.since(now), isNull);
    });
  });

  group('chart data', () {
    WeeklyProgress week(DateTime start, double e1rm, {double volume = 100}) =>
        WeeklyProgress(
          weekStart: start,
          maxWeight: e1rm * 0.8,
          bestEstimatedOneRepMax: e1rm,
          volume: volume,
          sessions: 1,
          workingSets: 3,
        );

    test('ProgressMetric picks the value', () {
      final w = week(DateTime(2026, 12, 14), 80, volume: 900);
      expect(ProgressMetric.oneRepMax.of(w), 80);
      expect(ProgressMetric.maxWeight.of(w), 64);
      expect(ProgressMetric.volume.of(w), 900);
    });

    test('chartPoints: x in weeks with gaps, zero values skipped, records', () {
      final points = chartPoints([
        week(DateTime(2026, 10, 19), 0), // bodyweight only
        week(DateTime(2026, 10, 26), 80),
        week(DateTime(2026, 11, 2), 78),
        // DST change on 25 Oct and a 2-week gap.
        week(DateTime(2026, 11, 16), 85),
        week(DateTime(2026, 11, 23), 85),
      ], ProgressMetric.oneRepMax);
      expect(points.map((p) => p.x), [0, 1, 3, 4]);
      expect(points.map((p) => p.y), [80, 78, 85, 85]);
      expect(points.map((p) => p.isRecord), [true, false, true, false]);
      expect(chartPoints(const [], ProgressMetric.volume), isEmpty);
    });

    test('newRecordFlags', () {
      expect(newRecordFlags([0, 5, 5, 4, 6]), [
        false,
        true,
        false,
        false,
        true,
      ]);
      expect(newRecordFlags(const []), isEmpty);
    });
  });
}
