import 'package:drift/drift.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/domain/backup/backup_models.dart';
import 'package:gym_tracker/domain/exercises/video_link.dart';

/// Full export/import of all user data (see `domain/backup`).
class BackupRepository {
  BackupRepository(this._db);

  final AppDatabase _db;

  /// Reads everything into a [BackupData] (one consistent snapshot).
  Future<BackupData> exportAll({
    required DateTime now,
  }) => _db.transaction(() async {
    final muscles = _groupBy(
      await _db.select(_db.exerciseMuscles).get(),
      (m) => m.exerciseId,
    );
    final exercises = [
      for (final e in await (_db.select(
        _db.exercises,
      )..orderBy([(e) => OrderingTerm.asc(e.id)])).get())
        BackupExercise(
          id: e.id,
          seedKey: e.seedKey,
          name: e.name,
          description: e.description,
          equipment: e.equipment,
          isCustom: e.isCustom,
          isArchived: e.isArchived,
          videoUrl: e.videoUrl,
          tracking: e.tracking,
          muscles: {
            for (final m in muscles[e.id] ?? const <ExerciseMuscleRow>[])
              m.muscleId: m.role,
          },
        ),
    ];

    final planExercises = _groupBy(
      await (_db.select(
        _db.planExercises,
      )..orderBy([(e) => OrderingTerm.asc(e.position)])).get(),
      (e) => e.planDayId,
    );
    final days = _groupBy(
      await (_db.select(
        _db.planDays,
      )..orderBy([(d) => OrderingTerm.asc(d.position)])).get(),
      (d) => d.planId,
    );
    final plans = [
      for (final p in await (_db.select(
        _db.workoutPlans,
      )..orderBy([(p) => OrderingTerm.asc(p.id)])).get())
        BackupPlan(
          name: p.name,
          note: p.note,
          createdAt: p.createdAt,
          days: [
            for (final d in days[p.id] ?? const <PlanDayRow>[])
              BackupPlanDay(
                id: d.id,
                name: d.name,
                position: d.position,
                exercises: [
                  for (final e
                      in planExercises[d.id] ?? const <PlanExerciseRow>[])
                    BackupPlanExercise(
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
          ],
        ),
    ];

    final scheduled = [
      for (final s in await (_db.select(
        _db.scheduledWorkouts,
      )..orderBy([(s) => OrderingTerm.asc(s.date)])).get())
        BackupScheduledWorkout(
          date: s.date,
          timeOfDayMinutes: s.timeOfDayMinutes,
          planDayId: s.planDayId,
          note: s.note,
        ),
    ];

    final sets = _groupBy(
      await (_db.select(_db.setEntries)..orderBy([
            (s) => OrderingTerm.asc(s.exercisePosition),
            (s) => OrderingTerm.asc(s.setNumber),
            (s) => OrderingTerm.asc(s.id),
          ]))
          .get(),
      (s) => s.sessionId,
    );
    final sessions = [
      for (final s in await (_db.select(
        _db.workoutSessions,
      )..orderBy([(s) => OrderingTerm.asc(s.startedAt)])).get())
        BackupSession(
          date: s.date,
          startedAt: s.startedAt,
          endedAt: s.endedAt,
          planDayId: s.planDayId,
          note: s.note,
          sets: [
            for (final set in sets[s.id] ?? const <SetEntryRow>[])
              BackupSet(
                exerciseId: set.exerciseId,
                exercisePosition: set.exercisePosition,
                setNumber: set.setNumber,
                reps: set.reps,
                weight: set.weight,
                rpe: set.rpe,
                isWarmup: set.isWarmup,
                completedAt: set.completedAt,
                durationSeconds: set.durationSeconds,
                distanceMeters: set.distanceMeters,
                side: set.side,
              ),
          ],
        ),
    ];

    return BackupData(
      schemaVersion: _db.schemaVersion,
      exportedAt: now,
      exercises: exercises,
      plans: plans,
      scheduled: scheduled,
      sessions: sessions,
      settings: {
        for (final r in await _db.select(_db.appSettings).get()) r.key: r.value,
      },
      bodyMeasurements: [
        for (final m
            in await (_db.select(_db.bodyMeasurements)..orderBy([
                  (m) => OrderingTerm.asc(m.date),
                  (m) => OrderingTerm.asc(m.id),
                ]))
                .get())
          BackupBodyMeasurement(date: m.date, metric: m.metric, value: m.value),
      ],
    );
  });

  /// Replaces ALL user data with [data] in one transaction (all or nothing).
  ///
  /// Built-in exercises are matched by `seedKey` and updated (name, muscles,
  /// archived, ...); built-ins missing in the file stay untouched. Custom
  /// exercises, plans, schedule, sessions, settings and body measurements
  /// are replaced.
  Future<void> importAll(BackupData data) => _db.transaction(() async {
    // Children first (foreign keys).
    await _db.delete(_db.setEntries).go();
    await _db.delete(_db.workoutSessions).go();
    await _db.delete(_db.scheduledWorkouts).go();
    await _db.delete(_db.planExercises).go();
    await _db.delete(_db.planDays).go();
    await _db.delete(_db.workoutPlans).go();
    await _db.delete(_db.appSettings).go();
    await _db.delete(_db.bodyMeasurements).go();
    // Muscle links cascade.
    await (_db.delete(_db.exercises)..where((e) => e.seedKey.isNull())).go();

    final builtIn = {
      for (final e in await (_db.select(
        _db.exercises,
      )..where((e) => e.seedKey.isNotNull())).get())
        e.seedKey!: e.id,
    };

    final legacy = data.version < 3;
    final exerciseIds = <int, int>{};
    for (final e in data.exercises) {
      final row = ExercisesCompanion(
        seedKey: Value(e.seedKey),
        name: Value(e.name.trim()),
        description: Value(e.description),
        equipment: Value(e.equipment),
        isCustom: Value(e.isCustom),
        isArchived: Value(e.isArchived),
        videoUrl: Value(_safeVideoUrl(e.videoUrl)),
        // Files before v3 know no tracking: built-ins keep theirs.
        tracking: legacy && e.seedKey != null
            ? const Value.absent()
            : Value(e.tracking),
      );
      final existing = e.seedKey == null ? null : builtIn[e.seedKey];
      final int id;
      if (existing != null) {
        id = existing;
        await (_db.update(
          _db.exercises,
        )..where((x) => x.id.equals(id))).write(row);
        await (_db.delete(
          _db.exerciseMuscles,
        )..where((m) => m.exerciseId.equals(id))).go();
      } else {
        id = await _db.into(_db.exercises).insert(row);
      }
      exerciseIds[e.id] = id;
      await _db.batch((b) {
        b.insertAll(_db.exerciseMuscles, [
          for (final MapEntry(key: muscle, value: role) in e.muscles.entries)
            ExerciseMusclesCompanion.insert(
              exerciseId: id,
              muscleId: muscle,
              role: role,
            ),
        ]);
      });
    }

    final dayIds = <int, int>{};
    for (final p in data.plans) {
      final planId = await _db
          .into(_db.workoutPlans)
          .insert(
            WorkoutPlansCompanion.insert(
              name: p.name,
              note: Value(p.note),
              createdAt: Value(p.createdAt),
            ),
          );
      for (final d in p.days) {
        final dayId = await _db
            .into(_db.planDays)
            .insert(
              PlanDaysCompanion.insert(
                planId: planId,
                name: d.name,
                position: d.position,
              ),
            );
        dayIds[d.id] = dayId;
        await _db.batch((b) {
          b.insertAll(_db.planExercises, [
            for (final e in d.exercises)
              PlanExercisesCompanion.insert(
                planDayId: dayId,
                exerciseId: exerciseIds[e.exerciseId]!,
                position: e.position,
                targetSets: Value(e.targetSets),
                targetReps: Value(e.targetReps),
                targetWeight: Value(e.targetWeight),
                restSeconds: Value(e.restSeconds),
                targetDurationSeconds: Value(e.targetDurationSeconds),
              ),
          ]);
        });
      }
    }

    await _db.batch((b) {
      b.insertAll(_db.scheduledWorkouts, [
        for (final s in data.scheduled)
          ScheduledWorkoutsCompanion.insert(
            date: s.date,
            timeOfDayMinutes: Value(s.timeOfDayMinutes),
            planDayId: Value(dayIds[s.planDayId]),
            note: Value(s.note),
          ),
      ]);
    });

    for (final s in data.sessions) {
      final sessionId = await _db
          .into(_db.workoutSessions)
          .insert(
            WorkoutSessionsCompanion.insert(
              date: s.date,
              startedAt: s.startedAt,
              endedAt: Value(s.endedAt),
              planDayId: Value(dayIds[s.planDayId]),
              note: Value(s.note),
            ),
          );
      await _db.batch((b) {
        b.insertAll(_db.setEntries, [
          for (final set in s.sets)
            SetEntriesCompanion.insert(
              sessionId: sessionId,
              exerciseId: exerciseIds[set.exerciseId]!,
              exercisePosition: Value(set.exercisePosition),
              setNumber: set.setNumber,
              reps: set.reps,
              weight: set.weight,
              rpe: Value(set.rpe),
              isWarmup: Value(set.isWarmup),
              completedAt: Value(set.completedAt),
              durationSeconds: Value(set.durationSeconds),
              distanceMeters: Value(set.distanceMeters),
              side: Value(set.side),
            ),
        ]);
      });
    }

    await _db.batch((b) {
      b.insertAll(_db.appSettings, [
        for (final MapEntry(:key, :value) in data.settings.entries)
          AppSettingsCompanion.insert(key: key, value: value),
      ]);
      // A hand-edited file may contain the same day/metric twice: the last
      // value wins instead of failing on the unique key.
      final measurements = {
        for (final m in data.bodyMeasurements) (m.date, m.metric): m,
      };
      b.insertAll(_db.bodyMeasurements, [
        for (final m in measurements.values)
          BodyMeasurementsCompanion.insert(
            date: m.date,
            metric: m.metric,
            value: m.value,
          ),
      ]);
    });

    if (legacy) {
      // Old files logged timed built-ins (plank) as reps.
      await _db.syncSeedTracking();
      await _db.convertLegacyTimedSets();
    }
  });

  static Map<K, List<T>> _groupBy<T, K>(List<T> items, K Function(T) key) {
    final result = <K, List<T>>{};
    for (final item in items) {
      (result[key(item)] ??= []).add(item);
    }
    return result;
  }

  /// Links from a file are only kept if they are plain http(s) links.
  static String? _safeVideoUrl(String? url) {
    try {
      return normalizeVideoUrl(url);
    } on FormatException {
      return null;
    }
  }
}
