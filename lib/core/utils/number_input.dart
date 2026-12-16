import 'package:intl/intl.dart';

final NumberFormat _inputFormat = NumberFormat('0.##', 'de_DE');

/// Parses user input like "62,5", "62.5" or " 60 " → 62.5 / 60.
/// Returns null for empty or invalid input and for negative values.
double? parseDecimalInput(String input) {
  final normalized = input.trim().replaceAll(',', '.');
  if (normalized.isEmpty) return null;
  final value = double.tryParse(normalized);
  if (value == null || value.isNaN || value.isInfinite || value < 0) {
    return null;
  }
  return value;
}

/// Parses a non-negative whole number, null otherwise.
int? parseIntInput(String input) {
  final value = int.tryParse(input.trim());
  return (value == null || value < 0) ? null : value;
}

/// Formats a weight for an input field: 62.5 → "62,5", 60.0 → "60".
String formatDecimalInput(double value) => _inputFormat.format(value);
