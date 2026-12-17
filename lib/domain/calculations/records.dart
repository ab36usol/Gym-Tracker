import 'package:gym_tracker/domain/calculations/strength.dart';

/// Kinds of personal records celebrated during a workout.
enum RecordKind {
  weight('Höchstes Gewicht'),
  oneRepMax('Geschätztes 1RM');

  const RecordKind(this.label);

  final String label;
}

/// Best working-set values of an exercise BEFORE the set in question.
class PreviousBest {
  const PreviousBest({required this.maxWeight, required this.bestOneRepMax});

  final double maxWeight;
  final double bestOneRepMax;
}

/// A record beaten by one set: [value] replaces [previous].
class SetRecord {
  const SetRecord({
    required this.kind,
    required this.value,
    required this.previous,
  });

  final RecordKind kind;
  final double value;
  final double previous;

  double get improvement => value - previous;

  @override
  bool operator ==(Object other) =>
      other is SetRecord &&
      other.kind == kind &&
      other.value == value &&
      other.previous == previous;

  @override
  int get hashCode => Object.hash(kind, value, previous);

  @override
  String toString() => 'SetRecord($kind, $previous -> $value)';
}

/// Rounding noise ignored when comparing 1RM estimates.
const double _epsilon = 0.01;

/// Records a completed working set beats.
///
/// Without [previous] (first ever set of the exercise) nothing is
/// celebrated – every first set would otherwise be a "record". Equal values
/// are no record. A 1RM record is only reported when it differs from the
/// weight record (1 rep: 1RM == weight).
List<SetRecord> newRecords({
  required double weight,
  required int reps,
  required PreviousBest? previous,
}) {
  if (previous == null || reps <= 0 || weight <= 0) return const [];
  final records = <SetRecord>[];
  if (weight > previous.maxWeight + _epsilon && previous.maxWeight > 0) {
    records.add(
      SetRecord(
        kind: RecordKind.weight,
        value: weight,
        previous: previous.maxWeight,
      ),
    );
  }
  final oneRepMax = estimatedOneRepMax(weight, reps);
  final sameAsWeight = reps == 1 && records.isNotEmpty;
  if (!sameAsWeight &&
      previous.bestOneRepMax > 0 &&
      oneRepMax > previous.bestOneRepMax + _epsilon) {
    records.add(
      SetRecord(
        kind: RecordKind.oneRepMax,
        value: oneRepMax,
        previous: previous.bestOneRepMax,
      ),
    );
  }
  return records;
}
