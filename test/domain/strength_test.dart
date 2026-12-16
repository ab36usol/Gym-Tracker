import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/calculations/strength.dart';

void main() {
  group('estimatedOneRepMax (Epley)', () {
    test('applies w × (1 + reps/30)', () {
      expect(estimatedOneRepMax(100, 10), closeTo(133.333, 0.001));
      expect(estimatedOneRepMax(60, 5), closeTo(70, 1e-9));
      expect(estimatedOneRepMax(80, 30), closeTo(160, 1e-9));
    });

    test('1 rep returns the lifted weight itself', () {
      expect(estimatedOneRepMax(100, 1), 100);
      expect(estimatedOneRepMax(62.5, 1), 62.5);
    });

    test('returns 0 for zero/negative reps or weight', () {
      expect(estimatedOneRepMax(100, 0), 0);
      expect(estimatedOneRepMax(100, -3), 0);
      expect(estimatedOneRepMax(0, 10), 0);
      expect(estimatedOneRepMax(-5, 10), 0);
    });
  });

  group('volume', () {
    test('setVolume is reps × weight', () {
      expect(setVolume(10, 60), 600);
      expect(setVolume(8, 62.5), 500);
    });

    test('bodyweight / invalid sets add no volume', () {
      expect(setVolume(12, 0), 0);
      expect(setVolume(0, 100), 0);
    });

    test('totalVolume sums all sets', () {
      expect(
        totalVolume([
          (reps: 10, weight: 60.0),
          (reps: 8, weight: 62.5),
          (reps: 15, weight: 0.0),
        ]),
        1100,
      );
      expect(totalVolume(const []), 0);
    });
  });
}
