import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/exercise_aliases.dart';
import 'package:gym_tracker/domain/exercises/exercise_search.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

void main() {
  final json = jsonDecode(
    File('assets/seed/exercises.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final seeds = (json['exercises'] as List).cast<Map<String, dynamic>>();
  final exercises = [
    for (final (i, s) in seeds.indexed)
      Exercise(
        id: i + 1,
        seedKey: s['key'] as String,
        name: s['name'] as String,
        equipment: Equipment.tryParse(s['equipment'] as String)!,
        muscles: {
          for (final m in (s['primary'] as List? ?? const []).cast<String>())
            MuscleId.tryParse(m)!: MuscleRole.primary,
          for (final m in (s['secondary'] as List? ?? const []).cast<String>())
            MuscleId.tryParse(m)!: MuscleRole.secondary,
        },
      ),
  ];
  final keys = {for (final e in exercises) e.seedKey};
  List<String?> find(String q) => [
    for (final e in searchExercises(exercises, q)) e.seedKey,
  ];

  test('aliases and opposite pairs use existing seed keys', () {
    expect(keys, containsAll(kExerciseAliases.keys));
    for (final (a, b) in kOppositeExercises) {
      expect(keys, containsAll([a, b]));
      expect(oppositeSeedKey(a), b);
      expect(oppositeSeedKey(b), a);
    }
    expect(oppositeSeedKey('squat'), isNull);
    expect(oppositeSeedKey(null), isNull);
  });

  test('typical searches find the expected exercise first', () {
    expect(find('bench press').first, 'bench_press');
    expect(find('fliegende'), contains('dumbbell_fly'));
    expect(find('kurzhantel brust').first, 'dumbbell_bench_press');
    expect(find('butterfly').take(2), {'pec_deck', 'reverse_pec_deck'});
    expect(find('butterfly rückwärts'), ['reverse_pec_deck']);
    expect(find('po maschine'), contains('abductor_machine'));
    expect(find('joggen'), ['running']);
    expect(find('kniebeugen'), contains('squat'));
    expect(find('latzg'), contains('lat_pulldown'));
  });

  test('"rücken" lists back exercises, not "Bankdrücken"', () {
    final hits = find('rücken');
    expect(hits, containsAll(['lat_pulldown', 'barbell_row', 'deadlift']));
    expect(hits, isNot(contains('bench_press')));
  });
}
