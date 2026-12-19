import 'package:drift/drift.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

/// Workout sessions and their sets. Every change is written immediately, so
/// an app crash during a workout loses nothing.
class WorkoutRepository {
  WorkoutRepository(this._db, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  // --- Sessions --------------------------------------------------------------

  Future<int> startSession({
    DateTime? startedAt,
    int? planDayId,
    String? note,
  }) {
    final start = startedAt ?? _now();
    return _db
        .into(_db.workoutSessions)
        .insert(
          WorkoutSessionsCompanion.insert(
            date: dateOnly(start),
            startedAt: start,
            planDayId: Value(planDayId),
            note: Value(note),
          ),
        );
  }

  /// Ends the session. By default sets that were never ticked off are
  /// discarded, so only performed sets remain in the history.
  Future<void> finishSession(
    int sessionId, {
    DateTime? endedAt,
    bool discardOpenSets = true,
  }) => _db.transaction(() async {
    if (discardOpenSets) {
      await (_db.delete(_db.setEntries)..where(
            (s) => s.sessionId.equals(sessionId) & s.completedAt.isNull(),
          ))
          .go();
    }
    await (_db.update(_db.workoutSessions)
          ..where((s) => s.id.equals(sessionId)))
        .write(WorkoutSessionsCompanion(endedAt: Value(endedAt ?? _now())));
  });

  /// Emits the running (unfinished) session or null – drives the
  /// "Training fortsetzen" button and crash recovery.
  Stream<WorkoutSession?> watchRunningSession() =>
      (_db.select(_db.workoutSessions)
            ..where((s) => s.endedAt.isNull())
            ..orderBy([(s) => OrderingTerm.desc(s.startedAt)])
            ..limit(1))
          .watchSingleOrNull()
          .map((row) => row == null ? null : _toSession(row));

  Future<void> updateSessionNote(int sessionId, String? note) =>
      (_db.update(_db.workoutSessions)..where((s) => s.id.equals(sessionId)))
          .write(WorkoutSessionsCompanion(note: Value(note)));

  /// Deletes the session and (via cascade) all its sets.
  Future<void> deleteSession(int sessionId) => (_db.delete(
    _db.workoutSessions,
  )..where((s) => s.id.equals(sessionId))).go();

  Future<WorkoutSession?> getSession(int sessionId) async {
    final row = await (_db.select(
      _db.workoutSessions,
    )..where((s) => s.id.equals(sessionId))).getSingleOrNull();
    return row == null ? null : _toSession(row);
  }

  /// The most recent unfinished session, e.g. to resume after a crash.
  Future<WorkoutSession?> findRunningSession() async {
    final row =
        await (_db.select(_db.workoutSessions)
              ..where((s) => s.endedAt.isNull())
              ..orderBy([(s) => OrderingTerm.desc(s.startedAt)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _toSession(row);
  }

  /// Emits the session with its sets and re-emits whenever the session or
  /// any set changes.
  Stream<WorkoutSessionDetails?> watchSessionDetails(int sessionId) async* {
    yield await getSessionDetails(sessionId);
    final updates = _db.tableUpdates(
      TableUpdateQuery.onAllTables([_db.workoutSessions, _db.setEntries]),
    );
    await for (final _ in updates) {
      yield await getSessionDetails(sessionId);
    }
  }

  Future<WorkoutSessionDetails?> getSessionDetails(int sessionId) async {
    final row = await (_db.select(
      _db.workoutSessions,
    )..where((s) => s.id.equals(sessionId))).getSingleOrNull();
    if (row == null) return null;
    return WorkoutSessionDetails(
      session: _toSession(row),
      sets: await _setsOfSession(sessionId),
    );
  }

  // --- Sets ------------------------------------------------------------------

  /// Adds a set; `setNumber` continues the numbering of that exercise in the
  /// session. Pass [completed] = false for a prefilled, not yet done set.
  Future<int> addSet({
    required int sessionId,
    required int exerciseId,
    required int reps,
    required double weight,
    int exercisePosition = 0,
    double? rpe,
    bool isWarmup = false,
    bool completed = true,
    int? durationSeconds,
    int? distanceMeters,
    TrainedSide? side,
  }) {
    return _db.transaction(() async {
      final maxExpr = _db.setEntries.setNumber.max();
      final maxSet =
          await (_db.selectOnly(_db.setEntries)
                ..addColumns([maxExpr])
                ..where(
                  _db.setEntries.sessionId.equals(sessionId) &
                      _db.setEntries.exerciseId.equals(exerciseId),
                ))
              .map((r) => r.read(maxExpr))
              .getSingle();
      return _db
          .into(_db.setEntries)
          .insert(
            SetEntriesCompanion.insert(
              sessionId: sessionId,
              exerciseId: exerciseId,
              exercisePosition: Value(exercisePosition),
              setNumber: (maxSet ?? 0) + 1,
              reps: reps,
              weight: weight,
              rpe: Value(rpe),
              isWarmup: Value(isWarmup),
              completedAt: Value(completed ? _now() : null),
              durationSeconds: Value(durationSeconds),
              distanceMeters: Value(distanceMeters),
              side: Value(side),
            ),
          );
    });
  }

  Future<void> updateSet(
    int setId, {
    int? reps,
    double? weight,
    Value<double?> rpe = const Value.absent(),
    bool? isWarmup,
    int? durationSeconds,
    Value<int?> distanceMeters = const Value.absent(),
    Value<TrainedSide?> side = const Value.absent(),
  }) => (_db.update(_db.setEntries)..where((s) => s.id.equals(setId))).write(
    SetEntriesCompanion(
      reps: Value.absentIfNull(reps),
      weight: Value.absentIfNull(weight),
      rpe: rpe,
      isWarmup: Value.absentIfNull(isWarmup),
      durationSeconds: Value.absentIfNull(durationSeconds),
      distanceMeters: distanceMeters,
      side: side,
    ),
  );

  /// Side of one set (null = both sides).
  Future<void> updateSide(int setId, TrainedSide? side) =>
      updateSet(setId, side: Value(side));

  /// Side of all OPEN sets of an exercise in the session.
  Future<void> updateOpenSides(
    int sessionId,
    int exerciseId,
    TrainedSide? side,
  ) =>
      (_db.update(_db.setEntries)..where(
            (s) =>
                s.sessionId.equals(sessionId) &
                s.exerciseId.equals(exerciseId) &
                s.completedAt.isNull(),
          ))
          .write(SetEntriesCompanion(side: Value(side)));

  /// Moves all exercises behind [position] one step back, so another
  /// exercise fits in at `position + 1`.
  Future<void> makeRoomAfter(int sessionId, int position) => _db.customUpdate(
    'UPDATE set_entries SET exercise_position = exercise_position + 1 '
    'WHERE session_id = ?1 AND exercise_position > ?2',
    variables: [Variable.withInt(sessionId), Variable.withInt(position)],
    updates: {_db.setEntries},
  );

  /// Sets or clears (null) the distance of a cardio set.
  Future<void> updateDistance(int setId, int? meters) =>
      updateSet(setId, distanceMeters: Value(meters));

  /// Sets or clears (null) the RPE of a set.
  Future<void> updateRpe(int setId, double? rpe) =>
      updateSet(setId, rpe: Value(rpe));

  /// Inserts open warm-up sets BEFORE the existing sets of [exerciseId] in
  /// the session (the existing sets are renumbered behind them).
  Future<void> insertWarmupSets({
    required int sessionId,
    required int exerciseId,
    required int exercisePosition,
    required List<({int reps, double weight})> sets,
    TrainedSide? side,
  }) => _db.transaction(() async {
    if (sets.isEmpty) return;
    await _db.customUpdate(
      'UPDATE set_entries SET set_number = set_number + ?1 '
      'WHERE session_id = ?2 AND exercise_id = ?3',
      variables: [
        Variable.withInt(sets.length),
        Variable.withInt(sessionId),
        Variable.withInt(exerciseId),
      ],
      updates: {_db.setEntries},
    );
    for (final (i, s) in sets.indexed) {
      await _db
          .into(_db.setEntries)
          .insert(
            SetEntriesCompanion.insert(
              sessionId: sessionId,
              exerciseId: exerciseId,
              exercisePosition: Value(exercisePosition),
              setNumber: i + 1,
              reps: s.reps,
              weight: s.weight,
              isWarmup: const Value(true),
              side: Value(side),
            ),
          );
    }
  });

  /// Ticks a set off (or un-ticks it with [completed] = false).
  Future<void> setCompleted(int setId, {required bool completed}) =>
      (_db.update(_db.setEntries)..where((s) => s.id.equals(setId))).write(
        SetEntriesCompanion(completedAt: Value(completed ? _now() : null)),
      );

  /// Adds several (not yet completed) sets for an exercise in one go –
  /// used to prefill an exercise with last time's values.
  Future<void> addPrefilledSets({
    required int sessionId,
    required int exerciseId,
    required int exercisePosition,
    required List<SetValues> sets,
  }) => _db.transaction(() async {
    for (final s in sets) {
      await addSet(
        sessionId: sessionId,
        exerciseId: exerciseId,
        exercisePosition: exercisePosition,
        reps: s.reps,
        weight: s.weight,
        durationSeconds: s.durationSeconds,
        distanceMeters: s.distanceMeters,
        side: s.side,
        completed: false,
      );
    }
  });

  /// Removes an exercise (all its sets) from a session.
  Future<void> removeExerciseFromSession(int sessionId, int exerciseId) =>
      (_db.delete(_db.setEntries)..where(
            (s) =>
                s.sessionId.equals(sessionId) & s.exerciseId.equals(exerciseId),
          ))
          .go();

  Future<void> deleteSet(int setId) =>
      (_db.delete(_db.setEntries)..where((s) => s.id.equals(setId))).go();

  /// Completed sets of [exerciseId] from the most recent session (other than
  /// [excludeSessionId], or started before [beforeSessionId]) in which it
  /// was trained – used to prefill values.
  Future<List<SetEntry>> lastPerformance(
    int exerciseId, {
    int? excludeSessionId,
    int? beforeSessionId,
  }) async {
    final se = _db.setEntries;
    final ws = _db.workoutSessions;
    final lastSessionQuery =
        _db.selectOnly(se).join([innerJoin(ws, ws.id.equalsExp(se.sessionId))])
          ..addColumns([se.sessionId])
          ..where(se.exerciseId.equals(exerciseId) & se.completedAt.isNotNull())
          ..orderBy([OrderingTerm.desc(ws.startedAt)])
          ..limit(1);
    if (excludeSessionId != null) {
      lastSessionQuery.where(se.sessionId.equals(excludeSessionId).not());
    }
    if (beforeSessionId != null) {
      final reference = await getSession(beforeSessionId);
      if (reference == null) return const [];
      lastSessionQuery.where(
        ws.startedAt.isSmallerThanValue(reference.startedAt),
      );
    }
    final lastSessionId = await lastSessionQuery
        .map((r) => r.read(se.sessionId))
        .getSingleOrNull();
    if (lastSessionId == null) return const [];

    final rows =
        await (_db.select(se)
              ..where(
                (s) =>
                    s.sessionId.equals(lastSessionId) &
                    s.exerciseId.equals(exerciseId) &
                    s.completedAt.isNotNull(),
              )
              ..orderBy([(s) => OrderingTerm.asc(s.setNumber)]))
            .get();
    return rows.map(_toSet).toList();
  }

  /// Completed sets of [exerciseId] grouped by session, newest session first
  /// (at most [limit] sessions). Re-emits on every change.
  Stream<List<ExerciseHistoryEntry>> watchExerciseHistory(
    int exerciseId, {
    int limit = 20,
  }) {
    final se = _db.setEntries;
    final ws = _db.workoutSessions;
    final recentSessions =
        _db.selectOnly(ws).join([
            innerJoin(se, se.sessionId.equalsExp(ws.id), useColumns: false),
          ])
          ..addColumns([ws.id])
          ..where(se.exerciseId.equals(exerciseId) & se.completedAt.isNotNull())
          ..groupBy([ws.id])
          ..orderBy([OrderingTerm.desc(ws.startedAt)])
          ..limit(limit);

    final query =
        _db.select(se).join([innerJoin(ws, ws.id.equalsExp(se.sessionId))])
          ..where(
            se.exerciseId.equals(exerciseId) &
                se.completedAt.isNotNull() &
                se.sessionId.isInQuery(recentSessions),
          )
          ..orderBy([
            OrderingTerm.desc(ws.startedAt),
            OrderingTerm.asc(se.setNumber),
          ]);

    return query.watch().map((rows) {
      final bySession = <int, ExerciseHistoryEntry>{};
      for (final r in rows) {
        final session = r.readTable(ws);
        final set = _toSet(r.readTable(se));
        final entry = bySession[session.id];
        bySession[session.id] = entry == null
            ? ExerciseHistoryEntry(session: _toSession(session), sets: [set])
            : entry.copyWith(sets: [...entry.sets, set]);
      }
      return bySession.values.toList();
    });
  }

  // ---------------------------------------------------------------------------

  Future<List<SetEntry>> _setsOfSession(int sessionId) async {
    final rows =
        await (_db.select(_db.setEntries)
              ..where((s) => s.sessionId.equals(sessionId))
              ..orderBy([
                (s) => OrderingTerm.asc(s.exercisePosition),
                (s) => OrderingTerm.asc(s.exerciseId),
                (s) => OrderingTerm.asc(s.setNumber),
              ]))
            .get();
    return rows.map(_toSet).toList();
  }

  // --- Calendar ---------------------------------------------------------------

  /// Sessions on days in [from, to) with aggregated working-set numbers,
  /// ordered by start time. Running sessions are included.
  Stream<List<SessionOverview>> watchSessionOverviewsBetween(
    DateTime from,
    DateTime to,
  ) => _overviewQuery(from, to).watch().map(_mapOverviews);

  Selectable<QueryRow> _overviewQuery(DateTime from, DateTime to) =>
      _db.customSelect(
        _overviewSql,
        variables: [
          Variable<DateTime>(dateOnly(from)),
          Variable<DateTime>(dateOnly(to)),
        ],
        readsFrom: {_db.workoutSessions, _db.setEntries, _db.planDays},
      );

  static const String _working =
      'e.completed_at IS NOT NULL AND e.is_warmup = 0';

  static const String _overviewSql =
      '''
      SELECT s.*, d.name AS plan_day_name,
        COUNT(DISTINCT CASE WHEN $_working THEN e.exercise_id END)
          AS exercise_count,
        COALESCE(SUM(CASE WHEN $_working THEN 1 ELSE 0 END), 0)
          AS working_sets,
        COALESCE(SUM(CASE WHEN $_working THEN e.reps * e.weight ELSE 0 END), 0)
          AS volume
      FROM workout_sessions s
      LEFT JOIN plan_days d ON d.id = s.plan_day_id
      LEFT JOIN set_entries e ON e.session_id = s.id
      WHERE s.date >= ?1 AND s.date < ?2
      GROUP BY s.id
      ORDER BY s.started_at
      ''';

  List<SessionOverview> _mapOverviews(List<QueryRow> rows) => [
    for (final r in rows)
      SessionOverview(
        session: _toSession(_db.workoutSessions.map(r.data)),
        planDayName: r.readNullable<String>('plan_day_name'),
        exerciseCount: r.read<int>('exercise_count'),
        workingSets: r.read<int>('working_sets'),
        volume: r.read<double>('volume'),
      ),
  ];

  static WorkoutSession _toSession(WorkoutSessionRow r) => WorkoutSession(
    id: r.id,
    date: r.date,
    startedAt: r.startedAt,
    endedAt: r.endedAt,
    planDayId: r.planDayId,
    note: r.note,
  );

  static SetEntry _toSet(SetEntryRow r) => SetEntry(
    id: r.id,
    sessionId: r.sessionId,
    exerciseId: r.exerciseId,
    setNumber: r.setNumber,
    reps: r.reps,
    weight: r.weight,
    rpe: r.rpe,
    isWarmup: r.isWarmup,
    completedAt: r.completedAt,
    exercisePosition: r.exercisePosition,
    durationSeconds: r.durationSeconds,
    distanceMeters: r.distanceMeters,
    side: r.side,
  );
}
