import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:intl/intl.dart';

final NumberFormat _weightFormat = NumberFormat('#,##0.##', 'de_DE');
final NumberFormat _decimalFormat = NumberFormat('#,##0.#', 'de_DE');

/// "62,5 kg"
String formatWeight(double kg) => '${_weightFormat.format(kg)} kg';

/// "1.250 kg" – volumes, rounded to 1 decimal.
String formatVolume(double kg) => '${_decimalFormat.format(kg)} kg';

/// "10 × 62,5 kg", bodyweight: "10 Wdh."
String formatSet(int reps, double weightKg) =>
    weightKg > 0 ? '$reps × ${formatWeight(weightKg)}' : '$reps Wdh.';

/// Any logged set: "10 × 62,5 kg", "10 Wdh.", timed "0:45 min",
/// cardio "25:00 min · 5,2 km".
/// One-sided sets end with "(L)" / "(R)".
String formatSetEntry(SetEntry s) {
  final side = s.side;
  return side == null ? _setValues(s) : '${_setValues(s)} (${side.short})';
}

String _setValues(SetEntry s) {
  final duration = s.durationSeconds;
  if (duration == null) return formatSet(s.reps, s.weight);
  final distance = s.distanceMeters;
  return distance == null || distance <= 0
      ? formatSetDuration(duration)
      : '${formatSetDuration(duration)} · ${formatDistance(distance)}';
}

/// "Mi., 16.12.2026"
String formatDate(DateTime date) =>
    DateFormat('EE, dd.MM.yyyy', 'de_DE').format(date);

/// "16.12.2026"
String formatShortDate(DateTime date) =>
    DateFormat('dd.MM.yyyy', 'de_DE').format(date);

/// Workout duration: "0:42:17".
String formatDuration(Duration d) {
  final safe = d.isNegative ? Duration.zero : d;
  final h = safe.inHours;
  final m = safe.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = safe.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

/// Rest countdown: "1:30", "0:05".
String formatCountdown(Duration d) {
  final safe = d.isNegative ? Duration.zero : d;
  final m = safe.inMinutes;
  final s = safe.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Time of day from minutes since midnight: "18:05".
String formatTimeOfDay(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// Clock time of a DateTime: "18:05".
String formatClock(DateTime t) => formatTimeOfDay(t.hour * 60 + t.minute);

/// "1 Satz", "3 Sätze".
String formatCount(int n, String singular, String plural) =>
    '$n ${n == 1 ? singular : plural}';

/// "1 Übung", "4 Übungen".
String formatExerciseCount(int n) => formatCount(n, 'Übung', 'Übungen');

/// "1 Satz", "12 Sätze".
String formatSetCount(int n) => formatCount(n, 'Satz', 'Sätze');

/// Calculated weights (e.g. estimated 1RM), 1 decimal: "79,2 kg".
String formatCalculatedWeight(double kg) => '${_decimalFormat.format(kg)} kg';

/// Plain number with up to [decimals] decimals: "1,4", "62,5".
String formatNumber(double value, {int decimals = 1}) => NumberFormat(
  decimals > 0 ? '#,##0.${'#' * decimals}' : '#,##0',
  'de_DE',
).format(value);

/// Share as whole percent: 0.714 → "71 %".
String formatPercent(double share) => '${(share * 100).round()} %';

/// Calendar week: "KW 51".
String formatWeekOfYear(DateTime date) {
  // ISO 8601: the week containing the year's first Thursday is week 1.
  final thursday = date.add(Duration(days: DateTime.thursday - date.weekday));
  final firstDay = DateTime(thursday.year);
  final week = (thursday.difference(firstDay).inDays ~/ 7) + 1;
  return 'KW $week';
}

/// Longer durations: "45 min", "1 h 05 min", "12 h".
String formatHoursMinutes(Duration d) {
  final safe = d.isNegative ? Duration.zero : d;
  final h = safe.inHours;
  final m = safe.inMinutes.remainder(60);
  if (h == 0) return '$m min';
  if (m == 0) return '$h h';
  return '$h h ${m.toString().padLeft(2, '0')} min';
}

/// Body measurement: "82,4 kg", "18,5 %", "86 cm" (max. 1 decimal).
String formatBodyValue(double value, String unit) =>
    '${_decimalFormat.format(value)} $unit';

/// When a muscle is ready again, rounded up to the full hour:
/// "heute 18 Uhr", "morgen 9 Uhr", "Freitag 14 Uhr".
String formatReadyAt(DateTime readyAt, DateTime now) {
  final hour = readyAt.minute == 0 && readyAt.second == 0
      ? readyAt
      : DateTime(readyAt.year, readyAt.month, readyAt.day, readyAt.hour + 1);
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(hour.year, hour.month, hour.day);
  final days = (day.difference(today).inHours / 24).round();
  final dayText = switch (days) {
    <= 0 => 'heute',
    1 => 'morgen',
    _ => DateFormat('EEEE', 'de_DE').format(hour),
  };
  return '$dayText ${hour.hour} Uhr';
}
