import 'dart:math' as math;

import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/exercise_aliases.dart';
import 'package:gym_tracker/domain/exercises/exercise_filter.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/muscles/muscle_groups.dart';

/// Colloquial muscle names in addition to [MuscleId.label] and the group.
const Map<MuscleId, List<String>> _muscleWords = {
  MuscleId.frontDelts: ['Delta', 'Shoulder'],
  MuscleId.sideDelts: ['Delta', 'Shoulder'],
  MuscleId.rearDelts: ['Delta', 'Shoulder'],
  MuscleId.chest: ['Chest'],
  MuscleId.abs: ['Bauchmuskeln', 'Sixpack', 'Core'],
  MuscleId.obliques: ['Core'],
  MuscleId.traps: ['Nacken'],
  MuscleId.lats: ['Back'],
  MuscleId.glutes: ['Po', 'Hintern', 'Hüfte'],
  MuscleId.quads: ['Oberschenkel', 'Quads'],
  MuscleId.hamstrings: ['Oberschenkel', 'Hamstrings'],
  MuscleId.calves: ['Unterschenkel'],
  MuscleId.adductors: ['Innenschenkel'],
};

const Map<Equipment, List<String>> _equipmentWords = {
  Equipment.barbell: ['Barbell', 'LH'],
  Equipment.dumbbell: ['Dumbbell', 'KH', 'Hantel'],
  Equipment.machine: ['Gerät', 'Machine'],
  Equipment.cable: ['Cable', 'Kabel'],
  Equipment.bodyweight: ['Bodyweight', 'Eigengewicht'],
  Equipment.band: ['Band', 'Theraband'],
};

List<String> _words(String text) => [
  for (final w in foldForSearch(text).split(RegExp('[^a-z0-9]+')))
    if (w.isNotEmpty) w,
];

/// Everything that names a muscle: label, big group, colloquial words.
final Map<MuscleId, Set<String>> _muscleIndex = {
  for (final m in MuscleId.values)
    m: {
      ..._words(m.label),
      for (final MapEntry(key: group, value: muscles) in kMuscleGroups.entries)
        if (muscles.contains(m)) ..._words(group),
      for (final w in _muscleWords[m] ?? const <String>[]) ..._words(w),
    },
};

final Set<String> _allMuscleWords = {
  for (final words in _muscleIndex.values) ...words,
};

/// Score of one query word for [e] (0 = no match).
int _scoreWord(Exercise e, String word) {
  final nameWords = _words(e.name);
  if (nameWords.contains(word)) return 120;
  if (nameWords.any((w) => w.startsWith(word))) return 100;

  bool names(MuscleId m) => _muscleIndex[m]!.any(
    (w) => w == word || (word.length >= 3 && w.startsWith(word)),
  );
  if (e.primaryMuscles.any(names)) return 90;

  final aliases = [
    for (final a in kExerciseAliases[e.seedKey] ?? const <String>[])
      ..._words(a),
  ];
  if (aliases.any((w) => w.startsWith(word))) return 80;

  // Inside a word ("drücken" in "Bankdrücken") – but a muscle name must not
  // match by accident ("Rücken" is also part of "Bankdrücken").
  if (!_allMuscleWords.contains(word)) {
    if (foldForSearch(e.name).contains(word)) return 70;
    if (word.length >= 3 && aliases.any((w) => w.contains(word))) return 50;
  }
  final equipment = [
    ..._words(e.equipment.label),
    for (final w in _equipmentWords[e.equipment] ?? const <String>[])
      ..._words(w),
  ];
  if (equipment.any((w) => w.startsWith(word))) return 40;
  if (e.secondaryMuscles.any(names)) return 20;
  return 0;
}

/// Like [_scoreWord], but tolerates typos (1, long words 2 letters).
int _scoreWordFuzzy(Exercise e, String word) {
  final exact = _scoreWord(e, word);
  if (exact > 0 || word.length < 4) return exact;
  final allowed = word.length >= 8 ? 2 : 1;
  final candidates = [
    ..._words(e.name),
    for (final a in kExerciseAliases[e.seedKey] ?? const <String>[])
      ..._words(a),
    for (final m in e.primaryMuscles) ..._muscleIndex[m]!,
  ];
  for (final c in candidates) {
    if (editDistance(word, c) <= allowed) return 10;
    // Still typing: compare with the beginning of the longer word.
    if (c.length > word.length &&
        editDistance(word, c.substring(0, word.length)) <= allowed) {
      return 5;
    }
  }
  return 0;
}

/// Exercises matching EVERY word of [query] by name, other names, muscle,
/// muscle group or equipment, best match first (then alphabetical). Typos
/// are only tolerated if nothing matches exactly. Empty query: all.
List<Exercise> searchExercises(Iterable<Exercise> exercises, String query) {
  final words = _words(query);
  List<(Exercise, int)> run(int Function(Exercise, String) score) {
    final result = <(Exercise, int)>[];
    for (final e in exercises) {
      var total = 0;
      var matches = true;
      for (final w in words) {
        final s = score(e, w);
        if (s == 0) {
          matches = false;
          break;
        }
        total += s;
      }
      if (matches) result.add((e, total));
    }
    return result;
  }

  var hits = run(_scoreWord);
  if (hits.isEmpty) hits = run(_scoreWordFuzzy);
  hits.sort((a, b) {
    final byScore = b.$2.compareTo(a.$2);
    return byScore != 0
        ? byScore
        : foldForSearch(a.$1.name).compareTo(foldForSearch(b.$1.name));
  });
  return [for (final (e, _) in hits) e];
}

/// Edits (insert, delete, replace, swap neighbours) between [a] and [b].
int editDistance(String a, String b) {
  if (a == b) return 0;
  var beforePrevious = <int>[];
  var previous = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final current = [i];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var best = math.min(
        math.min(current[j - 1] + 1, previous[j] + 1),
        previous[j - 1] + cost,
      );
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        best = math.min(best, beforePrevious[j - 2] + 1);
      }
      current.add(best);
    }
    beforePrevious = previous;
    previous = current;
  }
  return previous.last;
}
