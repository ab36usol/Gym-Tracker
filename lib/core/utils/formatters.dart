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
