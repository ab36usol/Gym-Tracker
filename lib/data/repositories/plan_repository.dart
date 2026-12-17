import 'package:drift/drift.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:gym_tracker/domain/plans/plan_templates.dart';

/// Workout plans → days → exercises with targets.
class PlanRepository {
  PlanRepository(this._db);

  final AppDatabase _db;

  TableUpdateQuery get _planTables => TableUpdateQuery.onAllTables([
    _db.workoutPlans,
    _db.planDays,
    _db.planExercises,
  ]);

  /// Re-runs [load] whenever any plan table changes.
  Stream<T> _watch<T>(Future<T> Function() load) async* {
    yield await load();
    await for (final _ in _db.tableUpdates(_planTables)) {
      yield await load();
    }
  }

  // --- Plans -----------------------------------------------------------------

  /// All plans (with days and exercises), sorted by name.
  Stream<List<WorkoutPlan>> watchPlans() => _watch(getPlans);

  Future<List<WorkoutPlan>> getPlans() async {
    final plans = await (_db.select(
      _db.workoutPlans,
    )..orderBy([(p) => OrderingTerm.asc(p.name)])).get();
    final days = await _loadDays();
    return [
      for (final p in plans)
        WorkoutPlan(
          id: p.id,
          name: p.name,
          note: p.note,
          days: days.where((d) => d.planId == p.id).toList(),
        ),
    ];
  }

  Stream<WorkoutPlan?> watchPlan(int planId) => _watch(() => getPlan(planId));

  Future<WorkoutPlan?> getPlan(int planId) async {
    final p = await (_db.select(
      _db.workoutPlans,
    )..where((t) => t.id.equals(planId))).getSingleOrNull();
    if (p == null) return null;
    return WorkoutPlan(
      id: p.id,
      name: p.name,
      note: p.note,
      days: await _loadDays(planId: planId),
    );
  }

  Future<int> createPlan(String name, {String? note}) {
    _checkName(name);
    return _db
        .into(_db.workoutPlans)
        .insert(
          WorkoutPlansCompanion.insert(name: name.trim(), note: Value(note)),
        );
  }

  /// Copies [template] into a new plan (days, exercises, targets) in one
  /// transaction. Exercises are matched by seed key; missing ones (deleted
  /// built-ins) are skipped. Returns the new plan id.
  Future<int> createPlanFromTemplate(PlanTemplate template) =>
      _db.transaction(() async {
        final keys = {
          for (final d in template.days)
            for (final e in d.exercises) e.seedKey,
        };
        final rows = await (_db.select(
          _db.exercises,
        )..where((e) => e.seedKey.isIn(keys))).get();
        final idByKey = {for (final r in rows) r.seedKey!: r.id};
        final planId = await createPlan(template.name, note: template.note);
        for (final (dayPos, day) in template.days.indexed) {
          final dayId = await _db
              .into(_db.planDays)
              .insert(
                PlanDaysCompanion.insert(
                  planId: planId,
                  name: day.name,
                  position: dayPos,
                ),
              );
          var position = 0;
          for (final e in day.exercises) {
            final exerciseId = idByKey[e.seedKey];
            if (exerciseId == null) continue;
            await _db
                .into(_db.planExercises)
                .insert(
                  PlanExercisesCompanion.insert(
                    planDayId: dayId,
                    exerciseId: exerciseId,
                    position: position++,
                    targetSets: Value(e.sets),
                    targetReps: Value(e.reps),
                    restSeconds: Value(e.restSeconds),
                  ),
                );
          }
        }
        return planId;
      });

  Future<void> updatePlan(int planId, {required String name, String? note}) {
    _checkName(name);
    return (_db.update(
      _db.workoutPlans,
    )..where((p) => p.id.equals(planId))).write(
      WorkoutPlansCompanion(name: Value(name.trim()), note: Value(note)),
    );
  }

  /// Deletes the plan with its days/exercises. Past sessions and scheduled
  /// workouts keep existing (their plan day reference becomes null).
  Future<void> deletePlan(int planId) =>
      (_db.delete(_db.workoutPlans)..where((p) => p.id.equals(planId))).go();

  // --- Days ------------------------------------------------------------------

  Stream<PlanDay?> watchDay(int dayId) => _watch(() => getDay(dayId));

  Future<PlanDay?> getDay(int dayId) async {
    final days = await _loadDays(dayId: dayId);
    return days.isEmpty ? null : days.single;
  }

  Future<int> addDay(int planId, String name) async {
    _checkName(name);
    return _db.transaction(() async {
      final position = await _nextPosition(
        _db.planDays,
        _db.planDays.position,
        _db.planDays.planId.equals(planId),
      );
      return _db
          .into(_db.planDays)
          .insert(
            PlanDaysCompanion.insert(
              planId: planId,
              name: name.trim(),
              position: position,
            ),
          );
    });
  }

  Future<void> renameDay(int dayId, String name) {
    _checkName(name);
    return (_db.update(_db.planDays)..where((d) => d.id.equals(dayId))).write(
      PlanDaysCompanion(name: Value(name.trim())),
    );
  }

  Future<void> deleteDay(int dayId) =>
      (_db.delete(_db.planDays)..where((d) => d.id.equals(dayId))).go();

  /// Stores the order of days given by [orderedDayIds].
  Future<void> reorderDays(List<int> orderedDayIds) => _db.batch((b) {
    for (final (i, id) in orderedDayIds.indexed) {
      b.update(
        _db.planDays,
        PlanDaysCompanion(position: Value(i)),
        where: (d) => d.id.equals(id),
      );
    }
  });

  // --- Exercises of a day ----------------------------------------------------

  Future<int> addExercise(
    int dayId,
    int exerciseId, {
    int targetSets = 3,
    int? targetReps = 10,
    double? targetWeight,
    int restSeconds = 90,
    int? targetDurationSeconds,
  }) => _db.transaction(() async {
    final position = await _nextPosition(
      _db.planExercises,
      _db.planExercises.position,
      _db.planExercises.planDayId.equals(dayId),
    );
    return _db
        .into(_db.planExercises)
        .insert(
          PlanExercisesCompanion.insert(
            planDayId: dayId,
            exerciseId: exerciseId,
            position: position,
            targetSets: Value(targetSets),
            targetReps: Value(targetReps),
            targetWeight: Value(targetWeight),
            restSeconds: Value(restSeconds),
            targetDurationSeconds: Value(targetDurationSeconds),
          ),
        );
  });

  /// Updates targets (sets/reps/weight/rest/duration) of a plan exercise.
  Future<void> updateTargets(PlanExercise e) {
    if (e.targetSets < 1) {
      throw ArgumentError.value(e.targetSets, 'targetSets', 'must be >= 1');
    }
    return (_db.update(
      _db.planExercises,
    )..where((p) => p.id.equals(e.id))).write(
      PlanExercisesCompanion(
        targetSets: Value(e.targetSets),
        targetReps: Value(e.targetReps),
        targetWeight: Value(e.targetWeight),
        restSeconds: Value(e.restSeconds),
        targetDurationSeconds: Value(e.targetDurationSeconds),
      ),
    );
  }

  Future<void> removeExercise(int planExerciseId) => (_db.delete(
    _db.planExercises,
  )..where((p) => p.id.equals(planExerciseId))).go();

  Future<void> reorderExercises(List<int> orderedPlanExerciseIds) =>
      _db.batch((b) {
        for (final (i, id) in orderedPlanExerciseIds.indexed) {
          b.update(
            _db.planExercises,
            PlanExercisesCompanion(position: Value(i)),
            where: (p) => p.id.equals(id),
          );
        }
      });

  /// Rest time the plan defines for [exerciseId] on [dayId], if any.
  Future<int?> restSecondsFor(int dayId, int exerciseId) async {
    final row =
        await (_db.select(_db.planExercises)
              ..where(
                (p) =>
                    p.planDayId.equals(dayId) & p.exerciseId.equals(exerciseId),
              )
              ..orderBy([(p) => OrderingTerm.asc(p.position)])
              ..limit(1))
            .getSingleOrNull();
    return row?.restSeconds;
  }

  // ---------------------------------------------------------------------------

  Future<List<PlanDay>> _loadDays({int? planId, int? dayId}) async {
    final dayQuery = _db.select(_db.planDays)
      ..orderBy([(d) => OrderingTerm.asc(d.position)]);
    if (planId != null) dayQuery.where((d) => d.planId.equals(planId));
    if (dayId != null) dayQuery.where((d) => d.id.equals(dayId));
    final days = await dayQuery.get();
    if (days.isEmpty) return const [];

    final exercises =
        await (_db.select(_db.planExercises)
              ..where((p) => p.planDayId.isIn(days.map((d) => d.id)))
              ..orderBy([(p) => OrderingTerm.asc(p.position)]))
            .get();
    return [
      for (final d in days)
        PlanDay(
          id: d.id,
          planId: d.planId,
          name: d.name,
          position: d.position,
          exercises: [
            for (final e in exercises.where((e) => e.planDayId == d.id))
              PlanExercise(
                id: e.id,
                planDayId: e.planDayId,
                exerciseId: e.exerciseId,
                position: e.position,
                targetSets: e.targetSets,
                targetReps: e.targetReps,
                targetWeight: e.targetWeight,
                restSeconds: e.restSeconds,
                targetDurationSeconds: e.targetDurationSeconds,
              ),
          ],
        ),
    ];
  }

  Future<int> _nextPosition(
    TableInfo<Table, dynamic> table,
    GeneratedColumn<int> position,
    Expression<bool> where,
  ) async {
    final maxExpr = position.max();
    final max =
        await (_db.selectOnly(table)
              ..addColumns([maxExpr])
              ..where(where))
            .map((r) => r.read(maxExpr))
            .getSingle();
    return max == null ? 0 : max + 1;
  }

  static void _checkName(String name) {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
  }
}
