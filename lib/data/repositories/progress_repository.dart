import 'package:drift/drift.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/calculations/records.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/recovery/recovery.dart';
import 'package:gym_tracker/domain/stats/dashboard.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';

/// Read-only statistics. Aggregation per session happens in SQL; grouping into
/// weeks happens in the domain (`aggregateWeekly`) on those few rows.
///
/// Only *working sets* count: completed (`completed_at IS NOT NULL`) and not
/// warm-ups.
class ProgressRepository {
  ProgressRepository(this._db);

  final AppDatabase _db;

  /// Per-session aggregates of [exerciseId], oldest first.
  Stream<List<SessionExerciseSummary>> watchSessionSummaries(
    int exerciseId, {
    DateTime? since,
  }) => _summaryQuery(exerciseId, since).watch().map(_mapSummaries);

  /// Weekly chart data for [exerciseId] in [range].
  Stream<List<WeeklyProgress>> watchWeeklyProgress(
    int exerciseId,
    ProgressRange range, {
    DateTime? now,
  }) => watchSessionSummaries(
    exerciseId,
    since: range.since(now ?? DateTime.now()),
  ).map(aggregateWeekly);

  /// All-time records for [exerciseId].
  Stream<PersonalRecords> watchPersonalRecords(int exerciseId) =>
      watchSessionSummaries(exerciseId).map(personalRecords);

  /// Exercises with working sets, most recently trained first.
  Stream<List<TrainedExercise>> watchTrainedExercises() => _db
      .customSelect(
        '''
SELECT se.exercise_id AS exercise_id,
       MAX(ws.started_at) AS last_trained,
       COUNT(DISTINCT ws.id) AS session_count
FROM set_entries se
JOIN workout_sessions ws ON ws.id = se.session_id
WHERE se.completed_at IS NOT NULL AND se.is_warmup = 0
GROUP BY se.exercise_id
ORDER BY last_trained DESC, se.exercise_id ASC
''',
        readsFrom: {_db.setEntries, _db.workoutSessions},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            TrainedExercise(
              exerciseId: r.read<int>('exercise_id'),
              lastTrained: r.read<DateTime>('last_trained'),
              sessionCount: r.read<int>('session_count'),
            ),
        ],
      );

  /// Muscles of every **distinct** exercise with at least one working set in a
  /// session on [day]: `exerciseId -> {muscle: role}`. Input for
  /// `muscleHeatmapIntensity`.
  Stream<Map<int, Map<MuscleId, MuscleRole>>> watchTrainedMusclesOn(
    DateTime day,
  ) {
    final se = _db.setEntries;
    final ws = _db.workoutSessions;
    final em = _db.exerciseMuscles;

    final trainedExerciseIds =
        _db.selectOnly(se).join([
            innerJoin(ws, ws.id.equalsExp(se.sessionId), useColumns: false),
          ])
          ..addColumns([se.exerciseId])
          ..where(
            ws.date.isBiggerOrEqualValue(dateOnly(day)) &
                ws.date.isSmallerThanValue(nextDay(day)) &
                se.completedAt.isNotNull() &
                se.isWarmup.equals(false),
          );

    final query = _db.select(em)
      ..where((m) => m.exerciseId.isInQuery(trainedExerciseIds));

    return query.watch().map((rows) {
      final result = <int, Map<MuscleId, MuscleRole>>{};
      for (final r in rows) {
        (result[r.exerciseId] ??= {})[r.muscleId] = r.role;
      }
      return result;
    });
  }

  /// Sides of the working sets per exercise on [day] (null = both sides),
  /// see `oneSidedMuscles`.
  Stream<Map<int, Set<TrainedSide?>>> watchTrainedSidesOn(DateTime day) => _db
      .customSelect(
        '''
SELECT DISTINCT se.exercise_id AS exercise_id, se.side AS side
FROM set_entries se
JOIN workout_sessions ws ON ws.id = se.session_id
WHERE se.completed_at IS NOT NULL
  AND se.is_warmup = 0
  AND ws.date >= ?1 AND ws.date < ?2
''',
        variables: [
          Variable<DateTime>(dateOnly(day)),
          Variable<DateTime>(nextDay(day)),
        ],
        readsFrom: {_db.setEntries, _db.workoutSessions},
      )
      .watch()
      .map((rows) {
        final result = <int, Set<TrainedSide?>>{};
        for (final r in rows) {
          (result[r.read<int>('exercise_id')] ??= {}).add(
            TrainedSide.tryParse(r.readNullable<String>('side')),
          );
        }
        return result;
      });

  /// Sets for muscle statistics: a one-sided set is half a set (left +
  /// right = one set).
  static const _weightedSets =
      'SUM(CASE WHEN se.side IS NULL THEN 1.0 ELSE 0.5 END)';

  /// Working sets per session and exercise completed since [since]
  /// (input for the recovery estimate). Counts a running workout live.
  Stream<List<ExerciseLoad>> watchExerciseLoadsSince(DateTime since) => _db
      .customSelect(
        '''
SELECT se.exercise_id AS exercise_id,
       MAX(se.completed_at) AS at,
       $_weightedSets AS sets
FROM set_entries se
WHERE se.completed_at IS NOT NULL
  AND se.is_warmup = 0
  AND se.completed_at >= ?1
GROUP BY se.session_id, se.exercise_id
''',
        variables: [Variable<DateTime>(since)],
        readsFrom: {_db.setEntries},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            ExerciseLoad(
              exerciseId: r.read<int>('exercise_id'),
              at: r.read<DateTime>('at'),
              sets: r.read<double>('sets'),
            ),
        ],
      );

  // ---------------------------------------------------------------------------

  // Keep the e1RM expression in sync with domain `estimatedOneRepMax`
  // (Epley) – covered by progress_repository_test.
  /// Sessions and working sets per exercise since [since] (all time if
  /// null). Aggregated in SQL.
  Stream<List<ExerciseUsage>> watchExerciseUsage({DateTime? since}) => _db
      .customSelect(
        '''
SELECT se.exercise_id AS exercise_id,
       COUNT(DISTINCT ws.id) AS sessions,
       COUNT(*) AS working_sets,
       $_weightedSets AS weighted_sets
FROM set_entries se
JOIN workout_sessions ws ON ws.id = se.session_id
WHERE se.completed_at IS NOT NULL
  AND se.is_warmup = 0
  AND (?1 IS NULL OR ws.date >= ?1)
GROUP BY se.exercise_id
''',
        variables: [Variable<DateTime>(since == null ? null : dateOnly(since))],
        readsFrom: {_db.setEntries, _db.workoutSessions},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            ExerciseUsage(
              exerciseId: r.read<int>('exercise_id'),
              sessions: r.read<int>('sessions'),
              workingSets: r.read<int>('working_sets'),
              weightedSets: r.read<double>('weighted_sets'),
            ),
        ],
      );

  /// Best working-set values of [exerciseId] without set [excludeSetId];
  /// null if there are no other working sets (first time). One-sided sets
  /// have their own records ([oneSided]).
  Future<PreviousBest?> bestBefore(
    int exerciseId, {
    required int excludeSetId,
    bool oneSided = false,
  }) async {
    final row = await _db
        .customSelect(
          '''
SELECT COUNT(*) AS n,
       MAX(se.weight) AS max_weight,
       MAX(CASE WHEN se.reps > 0 AND se.weight > 0
                THEN CASE WHEN se.reps = 1 THEN se.weight
                          ELSE se.weight * (1 + se.reps / 30.0) END
                ELSE 0 END) AS best_e1rm,
       COALESCE(MAX(se.duration_seconds), 0) AS max_duration,
       COALESCE(MAX(se.distance_meters), 0) AS max_distance
FROM set_entries se
WHERE se.exercise_id = ?1
  AND se.id != ?2
  AND (se.side IS NOT NULL) = ?3
  AND se.completed_at IS NOT NULL
  AND se.is_warmup = 0
''',
          variables: [
            Variable.withInt(exerciseId),
            Variable.withInt(excludeSetId),
            Variable.withBool(oneSided),
          ],
          readsFrom: {_db.setEntries},
        )
        .getSingle();
    if (row.read<int>('n') == 0) return null;
    return PreviousBest(
      maxWeight: row.read<double>('max_weight'),
      bestOneRepMax: row.read<double>('best_e1rm'),
      maxDurationSeconds: row.read<int>('max_duration'),
      maxDistanceMeters: row.read<int>('max_distance'),
    );
  }

  /// Best working-set values per exercise from all sessions that started
  /// BEFORE session [sessionId] (records of a past training stay records,
  /// even if they were beaten later). Exercises without history are absent.
  Future<Map<int, PreviousBest>> bestBeforeSession(
    int sessionId, {
    bool oneSided = false,
  }) async {
    final rows = await _db
        .customSelect(
          '''
SELECT se.exercise_id AS exercise_id,
       MAX(se.weight) AS max_weight,
       MAX(CASE WHEN se.reps > 0 AND se.weight > 0
                THEN CASE WHEN se.reps = 1 THEN se.weight
                          ELSE se.weight * (1 + se.reps / 30.0) END
                ELSE 0 END) AS best_e1rm,
       COALESCE(MAX(se.duration_seconds), 0) AS max_duration,
       COALESCE(MAX(se.distance_meters), 0) AS max_distance
FROM set_entries se
JOIN workout_sessions ws ON ws.id = se.session_id
WHERE se.completed_at IS NOT NULL
  AND se.is_warmup = 0
  AND (se.side IS NOT NULL) = ?2
  AND ws.id != ?1
  AND ws.started_at < (SELECT started_at FROM workout_sessions WHERE id = ?1)
GROUP BY se.exercise_id
''',
          variables: [Variable.withInt(sessionId), Variable.withBool(oneSided)],
          readsFrom: {_db.setEntries, _db.workoutSessions},
        )
        .get();
    return {
      for (final r in rows)
        r.read<int>('exercise_id'): PreviousBest(
          maxWeight: r.read<double>('max_weight'),
          bestOneRepMax: r.read<double>('best_e1rm'),
          maxDurationSeconds: r.read<int>('max_duration'),
          maxDistanceMeters: r.read<int>('max_distance'),
        ),
    };
  }

  static const _summarySql = '''
SELECT ws.id AS session_id,
       ws.date AS date,
       MAX(se.weight) AS max_weight,
       MAX(CASE WHEN se.reps > 0 AND se.weight > 0
                THEN CASE WHEN se.reps = 1 THEN se.weight
                          ELSE se.weight * (1 + se.reps / 30.0) END
                ELSE 0 END) AS best_e1rm,
       SUM(CASE WHEN se.reps > 0 AND se.weight > 0
                THEN se.reps * se.weight ELSE 0 END) AS volume,
       COUNT(*) AS working_sets,
       COALESCE(MAX(se.duration_seconds), 0) AS max_duration,
       COALESCE(SUM(se.duration_seconds), 0) AS total_duration,
       COALESCE(MAX(se.distance_meters), 0) AS max_distance,
       COALESCE(SUM(se.distance_meters), 0) AS total_distance
FROM set_entries se
JOIN workout_sessions ws ON ws.id = se.session_id
WHERE se.exercise_id = ?1
  AND se.completed_at IS NOT NULL
  AND se.is_warmup = 0
  AND (?2 IS NULL OR ws.date >= ?2)
GROUP BY ws.id
ORDER BY ws.date ASC, ws.id ASC
''';

  Selectable<QueryRow> _summaryQuery(int exerciseId, DateTime? since) =>
      _db.customSelect(
        _summarySql,
        variables: [
          Variable.withInt(exerciseId),
          Variable<DateTime>(since == null ? null : dateOnly(since)),
        ],
        readsFrom: {_db.setEntries, _db.workoutSessions},
      );

  List<SessionExerciseSummary> _mapSummaries(List<QueryRow> rows) => [
    for (final r in rows)
      SessionExerciseSummary(
        sessionId: r.read<int>('session_id'),
        date: r.read<DateTime>('date'),
        maxWeight: r.read<double>('max_weight'),
        bestEstimatedOneRepMax: r.read<double>('best_e1rm'),
        volume: r.read<double>('volume'),
        workingSets: r.read<int>('working_sets'),
        maxDurationSeconds: r.read<int>('max_duration'),
        totalDurationSeconds: r.read<int>('total_duration'),
        maxDistanceMeters: r.read<int>('max_distance'),
        totalDistanceMeters: r.read<int>('total_distance'),
      ),
  ];
}
