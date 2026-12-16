import 'package:drift/drift.dart';
import 'package:gym_tracker/data/database/tables.dart';
import 'package:gym_tracker/data/seed/seed_exercises.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Muscles,
    Exercises,
    ExerciseMuscles,
    WorkoutPlans,
    PlanDays,
    PlanExercises,
    ScheduledWorkouts,
    WorkoutSessions,
    SetEntries,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// [seedLoader] provides the built-in exercise library; it is only read when
  /// the database is created (and by future migrations that add seed data).
  AppDatabase(super.executor, {this._seedLoader});

  final SeedJsonLoader? _seedLoader;

  /// Bump on every schema change and add a step in [migration].
  /// Then run: dart run drift_dev make-migrations
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await syncMuscles();
      await seedExercises();
    },
    onUpgrade: (m, from, to) async {
      // Future migrations go here (use the generated step-by-step helper
      // from `dart run drift_dev make-migrations`). Never drop user data.
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Inserts/updates the fixed muscle list from [MuscleId]. Idempotent.
  Future<void> syncMuscles() => batch((b) {
    b.insertAllOnConflictUpdate(muscles, [
      for (final m in MuscleId.values)
        MusclesCompanion.insert(
          id: m,
          svgId: m.svgId,
          name: m.label,
          side: m.side,
          sortOrder: m.index,
        ),
    ]);
  });

  /// Inserts built-in exercises whose `seedKey` does not exist yet.
  /// Existing rows (possibly edited by the user) are left untouched.
  /// Returns the number of inserted exercises.
  Future<int> seedExercises() async {
    final loader = _seedLoader;
    if (loader == null) return 0;
    final seeds = parseSeedExercises(await loader());

    return transaction(() async {
      final existing =
          await (selectOnly(exercises)
                ..addColumns([exercises.seedKey])
                ..where(exercises.seedKey.isNotNull()))
              .map((row) => row.read(exercises.seedKey)!)
              .get();
      final existingKeys = existing.toSet();

      var inserted = 0;
      for (final seed in seeds) {
        if (existingKeys.contains(seed.key)) continue;
        final id = await into(exercises).insert(
          ExercisesCompanion.insert(
            seedKey: Value(seed.key),
            name: seed.name,
            description: Value(seed.description),
            equipment: seed.equipment,
          ),
        );
        await batch((b) {
          b.insertAll(exerciseMuscles, [
            for (final MapEntry(key: muscle, value: role)
                in seed.muscles.entries)
              ExerciseMusclesCompanion.insert(
                exerciseId: id,
                muscleId: muscle,
                role: role,
              ),
          ]);
        });
        inserted++;
      }
      return inserted;
    });
  }
}
