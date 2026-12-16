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
