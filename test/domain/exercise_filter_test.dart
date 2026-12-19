import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/exercise_filter.dart';
import 'package:gym_tracker/domain/exercises/exercise_search.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

Exercise _ex(
  int id,
  String name,
  Equipment equipment,
  Map<MuscleId, MuscleRole> muscles, {
  bool archived = false,
}) => Exercise(
  id: id,
  name: name,
  equipment: equipment,
  muscles: muscles,
  isArchived: archived,
);

void main() {
  final all = [
    _ex(1, 'Bankdrücken', Equipment.barbell, {
      MuscleId.chest: MuscleRole.primary,
      MuscleId.triceps: MuscleRole.secondary,
    }),
    _ex(2, 'Übung X', Equipment.machine, {MuscleId.quads: MuscleRole.primary}),
    _ex(3, 'Kurzhantel-Flys', Equipment.dumbbell, {
      MuscleId.chest: MuscleRole.primary,
    }),
    _ex(4, 'Alte Übung', Equipment.cable, {
      MuscleId.chest: MuscleRole.primary,
    }, archived: true),
    _ex(5, 'Trizepsdrücken am Kabel', Equipment.cable, {
      MuscleId.triceps: MuscleRole.primary,
    }),
  ];

  List<int> ids(List<Exercise> list) => list.map((e) => e.id).toList();

  test('no filter: all non-archived, sorted alphabetically', () {
    expect(ids(filterExercises(all)), [1, 3, 5, 2]);
  });

  test('includeArchived shows archived exercises', () {
    expect(ids(filterExercises(all, includeArchived: true)), contains(4));
  });

  test('search is case-insensitive and umlaut-tolerant', () {
    expect(ids(filterExercises(all, query: 'bank')), [1]);
    expect(ids(filterExercises(all, query: 'DRÜCKEN')), [1, 5]);
    expect(ids(filterExercises(all, query: 'druecken')), [1, 5]);
    expect(ids(filterExercises(all, query: 'drucken')), [1, 5]);
    expect(ids(filterExercises(all, query: 'ubung')), [2]);
    expect(ids(filterExercises(all, query: '  flys ')), [3]);
  });

  test('search by muscle, equipment and several words', () {
    expect(ids(filterExercises(all, query: 'brust')), [1, 3]);
    expect(ids(filterExercises(all, query: 'kurzhantel brust')), [3]);
    expect(ids(filterExercises(all, query: 'kabel')), [5]);
    expect(ids(filterExercises(all, query: 'arme')), [5, 1]); // primary first
    // "Rücken" is a muscle group, not a part of "Bankdrücken".
    expect(filterExercises(all, query: 'rücken'), isEmpty);
  });

  test('typos are tolerated if nothing matches exactly', () {
    expect(ids(filterExercises(all, query: 'bankdrüken')), [1]);
    expect(ids(filterExercises(all, query: 'trizpes')), contains(5));
    expect(filterExercises(all, query: 'xyzxyz'), isEmpty);
  });

  test('muscle group lists exercises that mainly train it', () {
    expect(ids(filterExercises(all, group: 'Arme')), [5]);
    expect(ids(filterExercises(all, group: 'Brust')), [1, 3]);
  });

  test('editDistance counts swapped neighbours once', () {
    expect(editDistance('trizpes', 'trizeps'), 1);
    expect(editDistance('abc', 'abc'), 0);
    expect(editDistance('', 'abc'), 3);
  });

  test('muscle filter matches primary and secondary', () {
    expect(ids(filterExercises(all, muscle: MuscleId.triceps)), [1, 5]);
  });

  test('equipment filter', () {
    expect(ids(filterExercises(all, equipment: Equipment.cable)), [5]);
  });

  test('filters combine', () {
    expect(
      ids(
        filterExercises(
          all,
          query: 'drück',
          muscle: MuscleId.chest,
          equipment: Equipment.barbell,
        ),
      ),
      [1],
    );
  });

  test('Exercise exposes primary/secondary muscles', () {
    final bench = all.first;
    expect(bench.primaryMuscles, [MuscleId.chest]);
    expect(bench.secondaryMuscles, [MuscleId.triceps]);
  });
}
