import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

/// Filters [exercises] by a free-text [query] (case-insensitive, also matches
/// umlauts), a [muscle] (primary or secondary) and [equipment].
///
/// Results are sorted alphabetically (German-friendly, umlauts folded).
List<Exercise> filterExercises(
  Iterable<Exercise> exercises, {
  String query = '',
  MuscleId? muscle,
  Equipment? equipment,
  bool includeArchived = false,
}) {
  final needle = foldForSearch(query.trim());
  final result =
      exercises.where((e) {
        if (!includeArchived && e.isArchived) return false;
        if (equipment != null && e.equipment != equipment) return false;
        if (muscle != null && !e.muscles.containsKey(muscle)) return false;
        if (needle.isNotEmpty && !foldForSearch(e.name).contains(needle)) {
          return false;
        }
        return true;
      }).toList()..sort(
        (a, b) => foldForSearch(a.name).compareTo(foldForSearch(b.name)),
      );
  return result;
}

/// Lower-cases and folds German umlauts/ß so that "uebung", "Übung" and
/// "ubung" all compare equal.
String foldForSearch(String input) {
  final lower = input.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(switch (char) {
      'ä' => 'a',
      'ö' => 'o',
      'ü' => 'u',
      'ß' => 'ss',
      _ => char,
    });
  }
  return buffer
      .toString()
      .replaceAll('ae', 'a')
      .replaceAll('oe', 'o')
      .replaceAll('ue', 'u');
}
