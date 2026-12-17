import 'package:drift/drift.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/domain/achievements/achievements.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

/// Loads the whole training history as [AchievementInput] (achievements are
/// derived, nothing is stored).
class AchievementRepository {
  AchievementRepository(this._db);

  final AppDatabase _db;

  TableUpdateQuery get _tables => TableUpdateQuery.onAllTables([
    _db.workoutSessions,
    _db.setEntries,
    _db.exercises,
    _db.exerciseMuscles,
    _db.bodyMeasurements,
    _db.scheduledWorkouts,
  ]);

  /// Reloads whenever a relevant table changes. [now] is read on every load.
  Stream<AchievementInput> watchInput(DateTime Function() now) async* {
    yield await load(now());
    await for (final _ in _db.tableUpdates(_tables)) {
      yield await load(now());
    }
  }

  Future<AchievementInput> load(DateTime now) => _db.transaction(() async {
    final sessions = await (_db.select(
      _db.workoutSessions,
    )..where((s) => s.endedAt.isNotNull())).get();
    final sets =
        await (_db.select(_db.setEntries)
              ..where((s) => s.completedAt.isNotNull() & s.isWarmup.not())
              ..orderBy([
                (s) => OrderingTerm.asc(s.completedAt),
                (s) => OrderingTerm.asc(s.id),
              ]))
            .get();
    final setsBySession = <int, List<AchievementSet>>{};
    for (final s in sets) {
      (setsBySession[s.sessionId] ??= []).add(
        AchievementSet(
          exerciseId: s.exerciseId,
          reps: s.reps,
          weight: s.weight,
        ),
      );
    }
    final keys = await (_db.select(
      _db.exercises,
    )..where((e) => e.seedKey.isNotNull())).get();
    final muscles = <int, Map<MuscleId, MuscleRole>>{};
    for (final m in await _db.select(_db.exerciseMuscles).get()) {
      (muscles[m.exerciseId] ??= {})[m.muscleId] = m.role;
    }
    final weights = await (_db.select(
      _db.bodyMeasurements,
    )..where((m) => m.metric.equalsValue(BodyMetric.weight))).get();
    final scheduled = await _db.select(_db.scheduledWorkouts).get();

    return AchievementInput(
      now: now,
      sessions: [
        for (final s in sessions)
          AchievementSession(
            date: s.date,
            startedAt: s.startedAt,
            endedAt: s.endedAt!,
            planDayId: s.planDayId,
            sets: setsBySession[s.id] ?? const [],
          ),
      ],
      exerciseKeys: {for (final e in keys) e.id: e.seedKey!},
      exerciseMuscles: muscles,
      bodyEntries: [
        for (final w in weights)
          BodyEntry(date: w.date, metric: w.metric, value: w.value),
      ],
      scheduled: [
        for (final s in scheduled) (date: s.date, planDayId: s.planDayId),
      ],
    );
  });
}
