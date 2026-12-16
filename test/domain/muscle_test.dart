import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

void main() {
  test('muscle svg ids and labels are unique', () {
    final svgIds = MuscleId.values.map((m) => m.svgId).toSet();
    final labels = MuscleId.values.map((m) => m.label).toSet();
    expect(svgIds, hasLength(MuscleId.values.length));
    expect(labels, hasLength(MuscleId.values.length));
  });

  test('contains the 17 required muscle groups', () {
    expect(MuscleId.values, hasLength(17));
  });

  test('tryParse round-trips names', () {
    for (final m in MuscleId.values) {
      expect(MuscleId.tryParse(m.name), m);
    }
    for (final e in Equipment.values) {
      expect(Equipment.tryParse(e.name), e);
    }
    expect(MuscleId.tryParse('wings'), isNull);
    expect(Equipment.tryParse('spaceship'), isNull);
  });
}
