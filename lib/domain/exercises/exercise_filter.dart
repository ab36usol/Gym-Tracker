import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/exercise_search.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/muscles/muscle_groups.dart';

/// Filters [exercises] by a free-text [query] (name, other names, muscle,
/// equipment; see `searchExercises`), a [muscle] (primary or
/// secondary) or muscle [group] (primary) and [equipment].
///
/// Without a query the results are sorted alphabetically (German-friendly,
/// umlauts folded), with a query the best matches come first.
List<Exercise> filterExercises(
  Iterable<Exercise> exercises, {
  String query = '',
  MuscleId? muscle,
  String? group,
  Equipment? equipment,
  bool includeArchived = false,
}) {
  final groupMuscles = kMuscleGroups[group];
  return searchExercises(
    exercises.where((e) {
      if (!includeArchived && e.isArchived) return false;
      if (equipment != null && e.equipment != equipment) return false;
      if (muscle != null && !e.muscles.containsKey(muscle)) return false;
      // A whole group lists only exercises that mainly train it.
      if (groupMuscles != null &&
          !e.primaryMuscles.any(groupMuscles.contains)) {
        return false;
      }
      return true;
    }),
    query,
  );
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
