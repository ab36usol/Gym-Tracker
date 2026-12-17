import 'package:gym_tracker/domain/core/date_utils.dart';

/// Body measurements the user can track (one value per metric and day).
///
/// [name] is persisted in the database and in backups – never rename
/// existing values, only add new ones.
enum BodyMetric {
  weight('Körpergewicht', 'kg', min: 20, max: 400),
  bodyFat('Körperfett', '%', min: 2, max: 70),
  chest('Brust', 'cm', min: 40, max: 200),
  waist('Taille', 'cm', min: 40, max: 200),
  hips('Hüfte', 'cm', min: 40, max: 200),
  upperArm('Oberarm', 'cm', min: 10, max: 80),
  thigh('Oberschenkel', 'cm', min: 20, max: 120),
  calf('Wade', 'cm', min: 15, max: 80),
  neck('Hals', 'cm', min: 20, max: 70),
  shoulders('Schultern', 'cm', min: 60, max: 200);

  const BodyMetric(
    this.label,
    this.unit, {
    required this.min,
    required this.max,
  });

  /// German display name.
  final String label;
  final String unit;

  /// Plausible range; values outside are rejected as typos.
  final double min;
  final double max;

  /// Where a lower value is usually the goal (only used for colouring).
  bool get lowerIsBetter => this == bodyFat || this == waist || this == hips;
}

/// One stored measurement.
class BodyEntry {
  const BodyEntry({
    required this.date,
    required this.metric,
    required this.value,
  });

  /// Local midnight of the day.
  final DateTime date;
  final BodyMetric metric;
  final double value;

  @override
  bool operator ==(Object other) =>
      other is BodyEntry &&
      other.date == date &&
      other.metric == metric &&
      other.value == value;

  @override
  int get hashCode => Object.hash(date, metric, value);

  @override
  String toString() => 'BodyEntry($date, ${metric.name}, $value)';
}

/// Result of [parseBodyValue].
sealed class BodyValueInput {
  const BodyValueInput();
}

/// Field left empty: no value for this metric (deletes an existing one).
class BodyValueEmpty extends BodyValueInput {
  const BodyValueEmpty();
}

class BodyValueOk extends BodyValueInput {
  const BodyValueOk(this.value);

  final double value;
}

/// Not a number or outside the plausible range; [message] is German.
class BodyValueInvalid extends BodyValueInput {
  const BodyValueInvalid(this.message);

  final String message;
}

/// Parses user input like "82,4" for [metric] (comma or dot, max. 1
/// decimal place is kept).
BodyValueInput parseBodyValue(String text, BodyMetric metric) {
  final trimmed = text.trim().replaceAll(',', '.');
  if (trimmed.isEmpty) return const BodyValueEmpty();
  final value = double.tryParse(trimmed);
  if (value == null || !value.isFinite) {
    return const BodyValueInvalid('Keine gültige Zahl');
  }
  if (value < metric.min || value > metric.max) {
    String n(double v) => v.toStringAsFixed(0);
    return BodyValueInvalid('${n(metric.min)}–${n(metric.max)} ${metric.unit}');
  }
  return BodyValueOk((value * 10).roundToDouble() / 10);
}

/// Entries of [metric], oldest first, from [since] (inclusive; null = all).
List<BodyEntry> bodySeries(
  Iterable<BodyEntry> entries,
  BodyMetric metric, {
  DateTime? since,
}) =>
    entries
        .where(
          (e) =>
              e.metric == metric && (since == null || !e.date.isBefore(since)),
        )
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

/// Latest entry per metric (metrics without data are missing).
Map<BodyMetric, BodyEntry> latestPerMetric(Iterable<BodyEntry> entries) {
  final result = <BodyMetric, BodyEntry>{};
  for (final e in entries) {
    final current = result[e.metric];
    if (current == null || e.date.isAfter(current.date)) result[e.metric] = e;
  }
  return result;
}

/// Change of the latest value compared with the value [days] days before
/// it (the last entry on or before that day). Null if there is no such
/// earlier entry. [series] must be sorted oldest first.
({double change, DateTime since})? bodyChange(
  List<BodyEntry> series, {
  int days = 30,
}) {
  if (series.length < 2) return null;
  final last = series.last;
  final target = DateTime(
    last.date.year,
    last.date.month,
    last.date.day - days,
  );
  final before = series.lastWhere(
    (e) => !e.date.isAfter(target),
    orElse: () => series.first,
  );
  if (identical(before, last)) return null;
  return (change: last.value - before.value, since: before.date);
}

/// Average of the entries within the [windowDays] days up to each entry
/// (inclusive) – smooths daily weight fluctuations. Same length as
/// [series] (sorted oldest first).
List<double> movingAverage(List<BodyEntry> series, {int windowDays = 7}) {
  final result = <double>[];
  var start = 0;
  var sum = 0.0;
  for (var i = 0; i < series.length; i++) {
    sum += series[i].value;
    final from = DateTime(
      series[i].date.year,
      series[i].date.month,
      series[i].date.day - windowDays + 1,
    );
    while (series[start].date.isBefore(from)) {
      sum -= series[start].value;
      start++;
    }
    result.add(sum / (i - start + 1));
  }
  return result;
}

/// Days since [first] (x axis of the body chart; gaps stay visible).
double daysSince(DateTime first, DateTime date) =>
    daysBetween(first, date).toDouble();

/// Entries grouped by day, newest day first (history list).
List<({DateTime date, Map<BodyMetric, double> values})> bodyEntriesByDay(
  Iterable<BodyEntry> entries,
) {
  final byDay = <DateTime, Map<BodyMetric, double>>{};
  for (final e in entries) {
    (byDay[e.date] ??= {})[e.metric] = e.value;
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final d in days)
      (
        date: d,
        values: {
          for (final m in BodyMetric.values)
            if (byDay[d]!.containsKey(m)) m: byDay[d]![m]!,
        },
      ),
  ];
}
