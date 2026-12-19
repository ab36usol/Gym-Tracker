import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/progress_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  late WorkoutRepository repo;
  late ProgressRepository progress;
  late int curl;
  late int session;
  late int heavy;
  late int left;

  setUp(() async {
    db = createTestDatabase();
    repo = WorkoutRepository(db, clock: () => DateTime(2026, 12, 16, 18));
    progress = ProgressRepository(db);
    curl = await seededExerciseId(db, 'cable_curl');
    session = await repo.startSession();
    Future<int> add(double weight, TrainedSide? side) => repo.addSet(
      sessionId: session,
      exerciseId: curl,
      reps: 10,
      weight: weight,
      side: side,
    );
    heavy = await add(40, null);
    left = await add(20, TrainedSide.left);
    await add(22, TrainedSide.right);
  });
  tearDown(() => db.close());

  test('one-sided sets have their own records', () async {
    final both = await progress.bestBefore(curl, excludeSetId: left);
    expect(both!.maxWeight, 40);
    final oneSided = await progress.bestBefore(
      curl,
      excludeSetId: left,
      oneSided: true,
    );
    expect(oneSided!.maxWeight, 22);
    expect(await progress.bestBefore(curl, excludeSetId: heavy), isNull);
  });

  test('one-sided sets count half in the muscle statistics', () async {
    final usage = (await progress.watchExerciseUsage().first).single;
    expect(usage.workingSets, 3);
    expect(usage.weightedSets, 2);
    final load = await progress
        .watchExerciseLoadsSince(DateTime(2026, 12, 15))
        .first;
    expect(load.single.sets, 2);
  });

  test('sides of the day', () async {
    expect(await progress.watchTrainedSidesOn(DateTime(2026, 12, 16)).first, {
      curl: {null, TrainedSide.left, TrainedSide.right},
    });
    expect(
      await progress.watchTrainedSidesOn(DateTime(2026, 12, 15)).first,
      isEmpty,
    );
  });

  test('switching the side only changes open sets', () async {
    await repo.addSet(
      sessionId: session,
      exerciseId: curl,
      reps: 10,
      weight: 20,
      completed: false,
    );
    await repo.updateOpenSides(session, curl, TrainedSide.right);
    final sets = (await repo.getSessionDetails(session))!.sets;
    expect(sets.map((s) => s.side), [
      null,
      TrainedSide.left,
      TrainedSide.right,
      TrainedSide.right,
    ]);
  });
}
