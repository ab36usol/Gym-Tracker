import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/calculations/muscle_heatmap.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

const _p = MuscleRole.primary;
const _s = MuscleRole.secondary;

void main() {
  group('muscleLoadPoints', () {
    test('primary = 1 point, secondary = 0.5 points', () {
      final points = muscleLoadPoints({
        1: {MuscleId.chest: _p, MuscleId.triceps: _s},
      });
      expect(points, {MuscleId.chest: 1.0, MuscleId.triceps: 0.5});
    });

    test('sums over distinct exercises', () {
      final points = muscleLoadPoints({
        1: {MuscleId.chest: _p, MuscleId.triceps: _s}, // bench press
        2: {MuscleId.triceps: _p}, // pushdown
        3: {MuscleId.chest: _p, MuscleId.triceps: _p}, // dips
      });
      expect(points[MuscleId.chest], 2);
      expect(points[MuscleId.triceps], 2.5);
    });

    test('no exercises -> no points', () {
      expect(muscleLoadPoints(const {}), isEmpty);
    });
  });

  group('muscleHeatmapIntensity', () {
    test('untrained muscles are absent (= 0 / white)', () {
      final i = muscleHeatmapIntensity({
        1: {MuscleId.biceps: _p},
      });
      expect(i.containsKey(MuscleId.quads), isFalse);
    });

    test('one primary exercise = 1/3, secondary = 1/6', () {
      final i = muscleHeatmapIntensity({
        1: {MuscleId.chest: _p, MuscleId.frontDelts: _s},
      });
      expect(i[MuscleId.chest], closeTo(1 / 3, 1e-9));
      expect(i[MuscleId.frontDelts], closeTo(1 / 6, 1e-9));
    });

    test('3 primary exercises = fully red (1.0)', () {
      final i = muscleHeatmapIntensity({
        1: {MuscleId.chest: _p},
        2: {MuscleId.chest: _p},
        3: {MuscleId.chest: _p},
      });
      expect(i[MuscleId.chest], 1.0);
    });

    test('is capped at 1.0 above the threshold', () {
      final i = muscleHeatmapIntensity({
        for (var id = 1; id <= 6; id++) id: {MuscleId.quads: _p},
      });
      expect(i[MuscleId.quads], 1.0);
    });

    test('2 primary + 1 secondary = 2.5/3', () {
      final i = muscleHeatmapIntensity({
        1: {MuscleId.lats: _p},
        2: {MuscleId.lats: _p},
        3: {MuscleId.lats: _s},
      });
      expect(i[MuscleId.lats], closeTo(2.5 / 3, 1e-9));
    });

    test('respects a custom saturation threshold', () {
      final i = muscleHeatmapIntensity({
        1: {MuscleId.abs: _p},
      }, saturationPoints: 2);
      expect(i[MuscleId.abs], 0.5);
    });

    test('default threshold is 3', () {
      expect(kDefaultHeatmapSaturationPoints, 3);
    });
  });
}
