import 'package:drift/drift.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';

/// Body measurements (weight, body fat, circumferences).
class BodyRepository {
  BodyRepository(this._db);

  final AppDatabase _db;

  static BodyEntry _toEntry(BodyMeasurementRow r) =>
      BodyEntry(date: r.date, metric: r.metric, value: r.value);

  /// All measurements, oldest first.
  Stream<List<BodyEntry>> watchEntries() =>
      (_db.select(_db.bodyMeasurements)..orderBy([
            (m) => OrderingTerm.asc(m.date),
            (m) => OrderingTerm.asc(m.id),
          ]))
          .watch()
          .map((rows) => rows.map(_toEntry).toList());

  Future<Map<BodyMetric, double>> valuesOn(DateTime day) async {
    final rows = await (_db.select(
      _db.bodyMeasurements,
    )..where((m) => m.date.equals(dateOnly(day)))).get();
    return {for (final r in rows) r.metric: r.value};
  }

  /// Stores the values of one day: a value replaces the stored one, null
  /// deletes it, metrics missing in [values] stay untouched.
  Future<void> saveDay(DateTime day, Map<BodyMetric, double?> values) {
    final date = dateOnly(day);
    return _db.transaction(() async {
      for (final MapEntry(key: metric, :value) in values.entries) {
        if (value == null) {
          await (_db.delete(_db.bodyMeasurements)..where(
                (m) => m.date.equals(date) & m.metric.equalsValue(metric),
              ))
              .go();
        } else {
          await _db
              .into(_db.bodyMeasurements)
              .insert(
                BodyMeasurementsCompanion.insert(
                  date: date,
                  metric: metric,
                  value: value,
                ),
                onConflict: DoUpdate(
                  (_) => BodyMeasurementsCompanion(value: Value(value)),
                  target: [
                    _db.bodyMeasurements.date,
                    _db.bodyMeasurements.metric,
                  ],
                ),
              );
        }
      }
    });
  }

  /// Deletes all measurements of [day].
  Future<void> deleteDay(DateTime day) => (_db.delete(
    _db.bodyMeasurements,
  )..where((m) => m.date.equals(dateOnly(day)))).go();
}
