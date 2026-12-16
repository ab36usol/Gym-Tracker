import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/seed/seed_exercises.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

void main() {
  group('real seed asset', () {
    late List<SeedExercise> seeds;

    setUpAll(() async {
      seeds = parseSeedExercises(await File(kExerciseSeedAsset).readAsString());
    });

    test('contains at least 60 exercises', () {
      expect(seeds.length, greaterThanOrEqualTo(60));
    });

    test('names are unique', () {
      final names = seeds.map((s) => s.name).toSet();
      expect(names, hasLength(seeds.length));
    });

    test('contains the required classics', () {
      final names = seeds.map((s) => s.name).toSet();
      for (final required in [
        'Bankdrücken',
        'Schrägbankdrücken',
        'Kurzhantel-Flys',
        'Dips',
        'Liegestütz',
        'Kniebeuge',
        'Beinpresse',
        'Kreuzheben',
        'Rumänisches Kreuzheben',
        'Ausfallschritte',
        'Beinstrecker',
        'Klimmzüge',
        'Latzug',
        'Langhantelrudern',
        'Face Pulls',
        'Seitheben',
        'Reverse Flys',
        'Shrugs',
        'Hammercurls',
        'Trizepsdrücken am Kabel',
        'Crunches',
        'Hip Thrust',
      ]) {
        expect(names, contains(required), reason: required);
      }
    });

    test('every muscle group is trained by at least one exercise', () {
      final covered = seeds.expand((s) => s.allMuscles).toSet();
      expect(covered, containsAll(MuscleId.values));
    });
  });

  group('validation', () {
    String wrap(String exercise) => '{"exercises": [$exercise]}';

    test('rejects unknown muscles', () {
      expect(
        () => parseSeedExercises(
          wrap(
            '{"key":"a","name":"A","equipment":"barbell","primary":["wings"]}',
          ),
        ),
        throwsFormatException,
      );
    });

    test('rejects unknown equipment', () {
      expect(
        () => parseSeedExercises(
          wrap(
            '{"key":"a","name":"A","equipment":"rocket","primary":["chest"]}',
          ),
        ),
        throwsFormatException,
      );
    });

    test('rejects exercises without primary muscle', () {
      expect(
        () => parseSeedExercises(
          wrap(
            '{"key":"a","name":"A","equipment":"barbell","secondary":["chest"]}',
          ),
        ),
        throwsFormatException,
      );
    });

    test('rejects a muscle that is both primary and secondary', () {
      expect(
        () => parseSeedExercises(
          wrap(
            '{"key":"a","name":"A","equipment":"barbell",'
            '"primary":["chest"],"secondary":["chest"]}',
          ),
        ),
        throwsFormatException,
      );
    });

    test('rejects duplicate keys', () {
      const e =
          '{"key":"a","name":"A","equipment":"barbell","primary":["chest"]}';
      expect(
        () => parseSeedExercises('{"exercises": [$e, $e]}'),
        throwsFormatException,
      );
    });
  });
}

extension on SeedExercise {
  Iterable<MuscleId> get allMuscles => muscles.keys;
}
