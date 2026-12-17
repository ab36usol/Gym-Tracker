import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/calculations/records.dart';

void main() {
  const previous = PreviousBest(maxWeight: 62.5, bestOneRepMax: 79.2);

  test('first ever set is not celebrated', () {
    expect(newRecords(weight: 100, reps: 5, previous: null), isEmpty);
  });

  test('heavier weight is a weight record (and usually a 1RM record)', () {
    final records = newRecords(weight: 65, reps: 8, previous: previous);
    expect(records.map((r) => r.kind), [
      RecordKind.weight,
      RecordKind.oneRepMax,
    ]);
    expect(records.first.improvement, 2.5);
    expect(records.last.value, closeTo(82.33, 0.01));
  });

  test('more reps at the same weight is only a 1RM record', () {
    final records = newRecords(weight: 62.5, reps: 10, previous: previous);
    expect(records.single.kind, RecordKind.oneRepMax);
    expect(records.single.value, closeTo(83.33, 0.01));
  });

  test('equal or lower values are no record', () {
    expect(newRecords(weight: 62.5, reps: 8, previous: previous), isEmpty);
    expect(newRecords(weight: 57.5, reps: 10, previous: previous), isEmpty);
  });

  test('single rep: 1RM equals the weight, reported once', () {
    final records = newRecords(weight: 85, reps: 1, previous: previous);
    expect(records.single.kind, RecordKind.weight);
  });

  test('invalid sets are ignored', () {
    expect(newRecords(weight: 0, reps: 10, previous: previous), isEmpty);
    expect(newRecords(weight: 80, reps: 0, previous: previous), isEmpty);
  });
}
