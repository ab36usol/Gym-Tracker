import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/exercise_repository.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  late ExerciseRepository repo;

  setUp(() {
    db = createTestDatabase();
    repo = ExerciseRepository(db);
  });
  tearDown(() => db.close());

  test(
    'getAll returns seeded exercises with muscles, sorted by name',
    () async {
      final all = await repo.getAll();
      expect(all.length, greaterThanOrEqualTo(60));
      final names = all.map((e) => e.name).toList();
      expect(names, orderedEquals([...names]..sort()));

      final bench = all.firstWhere((e) => e.name == 'Bankdrücken');
      expect(bench.equipment, Equipment.barbell);
      expect(bench.primaryMuscles, [MuscleId.chest]);
      expect(bench.secondaryMuscles.toSet(), {
        MuscleId.frontDelts,
        MuscleId.triceps,
      });
    },
  );

  test('createCustom stores a custom exercise with muscles', () async {
    final id = await repo.createCustom(
      name: '  Meine Übung ',
      description: ' ',
      equipment: Equipment.cable,
      muscles: {
        MuscleId.lats: MuscleRole.primary,
        MuscleId.biceps: MuscleRole.secondary,
      },
    );
    final e = (await repo.getById(id))!;
    expect(e.name, 'Meine Übung');
    expect(e.description, isNull);
    expect(e.isCustom, isTrue);
    expect(e.muscles, {
      MuscleId.lats: MuscleRole.primary,
      MuscleId.biceps: MuscleRole.secondary,
    });
  });

  test('tracking: custom exercises keep theirs, built-ins come from the '
      'seed, update never changes it', () async {
    final id = await repo.createCustom(
      name: 'Rudern draußen',
      equipment: Equipment.other,
      muscles: const {MuscleId.lats: MuscleRole.primary},
      tracking: ExerciseTracking.cardio,
    );
    final created = (await repo.getById(id))!;
    expect(created.tracking, ExerciseTracking.cardio);
    await repo.update(
      created.copyWith(name: 'Rudern', tracking: ExerciseTracking.weightReps),
    );
    expect((await repo.getById(id))!.tracking, ExerciseTracking.cardio);

    final all = await repo.getAll();
    ExerciseTracking of(String key) =>
        all.singleWhere((e) => e.seedKey == key).tracking;
    expect(of('plank'), ExerciseTracking.duration);
    expect(of('running'), ExerciseTracking.cardio);
    expect(of('bench_press'), ExerciseTracking.weightReps);
  });

  test('createCustom rejects empty name and missing primary muscle', () {
    expect(
      () => repo.createCustom(
        name: ' ',
        equipment: Equipment.other,
        muscles: {MuscleId.abs: MuscleRole.primary},
      ),
      throwsArgumentError,
    );
    expect(
      () => repo.createCustom(
        name: 'X',
        equipment: Equipment.other,
        muscles: {MuscleId.abs: MuscleRole.secondary},
      ),
      throwsArgumentError,
    );
  });

  test('update replaces fields and muscles', () async {
    final id = await repo.createCustom(
      name: 'Alt',
      equipment: Equipment.machine,
      muscles: {MuscleId.chest: MuscleRole.primary},
    );
    final original = (await repo.getById(id))!;
    await repo.update(
      original.copyWith(
        name: 'Neu',
        equipment: Equipment.dumbbell,
        muscles: {MuscleId.quads: MuscleRole.primary},
      ),
    );
    final updated = (await repo.getById(id))!;
    expect(updated.name, 'Neu');
    expect(updated.equipment, Equipment.dumbbell);
    expect(updated.muscles, {MuscleId.quads: MuscleRole.primary});
  });

  test('archived exercises are hidden from the library', () async {
    final id = await repo.createCustom(
      name: 'Weg damit',
      equipment: Equipment.other,
      muscles: {MuscleId.abs: MuscleRole.primary},
    );
    await repo.setArchived(id, archived: true);

    final visible = await repo.getAll();
    expect(visible.any((e) => e.id == id), isFalse);
    final all = await repo.getAll(includeArchived: true);
    expect(all.firstWhere((e) => e.id == id).isArchived, isTrue);
  });

  test('watchAll emits updates', () async {
    final stream = repo.watchAll();
    final first = await stream.first;

    final id = await repo.createCustom(
      name: 'AAA Neue Übung',
      equipment: Equipment.other,
      muscles: {MuscleId.abs: MuscleRole.primary},
    );
    final next = await stream.firstWhere((l) => l.length > first.length);
    expect(next.first.id, id);
  });
}
