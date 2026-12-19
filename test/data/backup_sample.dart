import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/repositories/body_repository.dart';
import 'package:gym_tracker/data/repositories/exercise_repository.dart';
import 'package:gym_tracker/data/repositories/plan_repository.dart';
import 'package:gym_tracker/data/repositories/schedule_repository.dart';
import 'package:gym_tracker/data/repositories/settings_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/backup/backup_models.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/settings/preferences.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';

import 'test_database.dart';

/// Fills [db] with one of everything a backup contains.
Future<void> fillBackupSample(AppDatabase db) async {
  final exercises = ExerciseRepository(db);
  final custom = await exercises.createCustom(
    name: 'Meine Übung',
    description: 'Am Kabel, eng',
    equipment: Equipment.cable,
    muscles: const {
      MuscleId.lats: MuscleRole.primary,
      MuscleId.biceps: MuscleRole.secondary,
    },
    videoUrl: 'youtu.be/abc',
  );
  final bench = await seededExerciseId(db, 'bench_press');
  await exercises.setArchived(
    await seededExerciseId(db, 'squat'),
    archived: true,
  );

  final plans = PlanRepository(db);
  final plan = await plans.createPlan('PPL', note: 'Notiz');
  final push = await plans.addDay(plan, 'Push');
  final pull = await plans.addDay(plan, 'Pull');
  final plank = await seededExerciseId(db, 'plank');
  final running = await seededExerciseId(db, 'running');
  await plans.addExercise(
    push,
    bench,
    targetSets: 4,
    targetReps: 8,
    targetWeight: 60,
    restSeconds: 120,
  );
  await plans.addExercise(push, custom, targetReps: null);
  // Timed exercise with a target duration (format v3).
  await plans.addExercise(
    pull,
    plank,
    targetReps: null,
    targetDurationSeconds: 45,
  );

  final schedule = ScheduleRepository(db);
  await schedule.add(
    date: DateTime(2026, 12, 18),
    timeOfDayMinutes: 18 * 60,
    planDayId: push,
  );
  await schedule.add(date: DateTime(2026, 12, 20), note: 'Laufen');

  final workouts = WorkoutRepository(
    db,
    clock: () => DateTime(2026, 12, 14, 18, 30),
  );
  final session = await workouts.startSession(
    startedAt: DateTime(2026, 12, 14, 18),
    planDayId: push,
  );
  await workouts.addSet(
    sessionId: session,
    exerciseId: bench,
    reps: 10,
    weight: 40,
    isWarmup: true,
  );
  await workouts.addSet(
    sessionId: session,
    exerciseId: bench,
    reps: 8,
    weight: 62.5,
    rpe: 8.5,
  );
  await workouts.addSet(
    sessionId: session,
    exerciseId: custom,
    exercisePosition: 1,
    reps: 12,
    weight: 30,
    side: TrainedSide.left, // format v4
  );
  // Timed sets (format v3): hold and cardio with distance.
  await workouts.addSet(
    sessionId: session,
    exerciseId: plank,
    exercisePosition: 2,
    reps: 0,
    weight: 0,
    durationSeconds: 60,
  );
  await workouts.addSet(
    sessionId: session,
    exerciseId: running,
    exercisePosition: 3,
    reps: 0,
    weight: 0,
    durationSeconds: 1500,
    distanceMeters: 5200,
  );
  await workouts.finishSession(session, endedAt: DateTime(2026, 12, 14, 19, 5));

  final body = BodyRepository(db);
  await body.saveDay(DateTime(2026, 12, 10), const {
    BodyMetric.weight: 82.4,
    BodyMetric.waist: 86,
  });
  await body.saveDay(DateTime(2026, 12, 16), const {BodyMetric.weight: 81.9});

  await SettingsRepository(db).save(
    const UserPreferences(
      themeMode: AppThemeMode.dark,
      defaultRestSeconds: 120,
      weeklySetGoal: 10,
      reminderLeadMinutes: 30,
    ),
  );
}

/// [data] as JSON with database ids replaced by names, so exports of two
/// databases can be compared.
Map<String, Object?> comparableBackup(BackupData data) {
  final exerciseNames = {for (final e in data.exercises) e.id: e.name};
  final dayNames = {
    for (final p in data.plans)
      for (final d in p.days) d.id: '${p.name}/${d.name}',
  };
  Map<String, Object?> json(Object? Function() toJson) =>
      Map<String, Object?>.from(toJson()! as Map);

  return {
    'exercises': [
      for (final e in [
        ...data.exercises,
      ]..sort((a, b) => a.name.compareTo(b.name)))
        json(e.toJson)..remove('id'),
    ],
    'plans': [
      for (final p in data.plans)
        {
          ...json(p.toJson),
          'days': [
            for (final d in p.days)
              {
                ...json(d.toJson)..remove('id'),
                'exercises': [
                  for (final e in d.exercises)
                    {
                      ...json(e.toJson),
                      'exerciseId': exerciseNames[e.exerciseId],
                    },
                ],
              },
          ],
        },
    ],
    'scheduled': [
      for (final s in data.scheduled)
        {...json(s.toJson), 'planDayId': dayNames[s.planDayId]},
    ],
    'sessions': [
      for (final s in data.sessions)
        {
          ...json(s.toJson),
          'planDayId': dayNames[s.planDayId],
          'sets': [
            for (final set in s.sets)
              {
                ...json(set.toJson),
                'exerciseId': exerciseNames[set.exerciseId],
              },
          ],
        },
    ],
    'settings': data.settings,
    'bodyMeasurements': [for (final m in data.bodyMeasurements) m.toJson()],
  };
}
