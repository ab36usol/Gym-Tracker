import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/calculations/strength.dart';
import 'package:gym_tracker/domain/calculations/strength_estimate.dart';

DatedSet _s(DateTime date, int reps, double weight) =>
    (date: date, reps: reps, weight: weight);

void main() {
  final now = DateTime(2026, 12, 16, 18);

  group('weightForReps (inverse Epley)', () {
    test('12 reps ≈ 71 % of the 1RM', () {
      expect(weightForReps(80, 12), closeTo(57.14, 0.01));
      expect(oneRepMaxShareForReps(12), closeTo(0.714, 0.001));
    });

    test('is the inverse of estimatedOneRepMax', () {
      for (final reps in [2, 5, 8, 10, 12, 15]) {
        expect(
          estimatedOneRepMax(weightForReps(100, reps), reps),
          closeTo(100, 1e-9),
        );
      }
    });

    test('1 rep = the 1RM; invalid input = 0', () {
      expect(weightForReps(100, 1), 100);
      expect(weightForReps(0, 12), 0);
      expect(weightForReps(100, 0), 0);
    });
  });

  test('roundToStep rounds to available plates', () {
    expect(roundToStep(57.14), 57.5);
    expect(roundToStep(56.2), 55);
    expect(roundToStep(59.52), 60);
    expect(roundToStep(13, step: 1), 13);
    expect(roundToStep(-3), 0);
  });

  test('EstimateQuality by reps', () {
    expect(EstimateQuality.forReps(1), EstimateQuality.exact);
    expect(EstimateQuality.forReps(2), EstimateQuality.good);
    expect(EstimateQuality.forReps(kReliableRepLimit), EstimateQuality.good);
    expect(EstimateQuality.forReps(11), EstimateQuality.rough);
  });

  group('estimatePersonalOneRepMax', () {
    test('null without valid sets', () {
      expect(estimatePersonalOneRepMax(const [], now: now), isNull);
      expect(
        estimatePersonalOneRepMax([_s(now, 10, 0), _s(now, 0, 50)], now: now),
        isNull,
      );
    });

    test('best Epley value of recent sets', () {
      final e = estimatePersonalOneRepMax([
        _s(DateTime(2026, 12, 1), 10, 60), // 80
        _s(DateTime(2026, 12, 8), 8, 65), // 82.33
        _s(DateTime(2026, 12, 15), 5, 70), // 81.67
      ], now: now)!;
      expect(e.oneRepMax, closeTo(82.33, 0.01));
      expect(e.weight, 65);
      expect(e.reps, 8);
      expect(e.date, DateTime(2026, 12, 8));
      expect(e.isRecent, isTrue);
      expect(e.quality, EstimateQuality.good);
    });

    test('old sets are ignored when recent ones exist', () {
      final e = estimatePersonalOneRepMax([
        _s(DateTime(2026, 6, 1), 3, 100), // old, 110
        _s(DateTime(2026, 12, 10), 10, 60), // 80
      ], now: now)!;
      expect(e.oneRepMax, closeTo(80, 0.01));
    });

    test('falls back to old sets, marked as not recent', () {
      final e = estimatePersonalOneRepMax([
        _s(DateTime(2026, 6, 1), 3, 100),
      ], now: now)!;
      expect(e.oneRepMax, closeTo(110, 0.01));
      expect(e.isRecent, isFalse);
    });

    test('prefers reliable sets (≤ 10 reps) over high-rep sets', () {
      final e = estimatePersonalOneRepMax([
        _s(DateTime(2026, 12, 10), 20, 50), // 83.3 but rough
        _s(DateTime(2026, 12, 11), 6, 60), // 72
      ], now: now)!;
      expect(e.reps, 6);

      final onlyHigh = estimatePersonalOneRepMax([
        _s(DateTime(2026, 12, 10), 20, 50),
      ], now: now)!;
      expect(onlyHigh.quality, EstimateQuality.rough);
    });

    test('a real single counts exactly; ties pick the newer set', () {
      final e = estimatePersonalOneRepMax([
        _s(DateTime(2026, 12, 1), 1, 90),
        _s(DateTime(2026, 12, 9), 1, 90),
      ], now: now)!;
      expect(e.oneRepMax, 90);
      expect(e.date, DateTime(2026, 12, 9));
      expect(e.quality, EstimateQuality.exact);
    });
  });
}
