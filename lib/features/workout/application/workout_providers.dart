import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/data/repositories/plan_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/calculations/records.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/domain/plans/plan_logic.dart';
import 'package:gym_tracker/domain/training/training_aids.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'workout_providers.g.dart';

/// The unfinished session, if any (resume after closing/crashing the app).
@riverpod
Stream<WorkoutSession?> runningSession(Ref ref) =>
    ref.watch(workoutRepositoryProvider).watchRunningSession();

@riverpod
Stream<WorkoutSessionDetails?> sessionDetails(Ref ref, int sessionId) =>
    ref.watch(workoutRepositoryProvider).watchSessionDetails(sessionId);

/// Completed sets of [exerciseId] from the last session before [sessionId].
@riverpod
Future<List<SetEntry>> lastPerformance(
  Ref ref,
  int exerciseId,
  int sessionId,
) => ref
    .watch(workoutRepositoryProvider)
    .lastPerformance(exerciseId, excludeSessionId: sessionId);

/// Completed sets of [exerciseId] from the last session that started before
/// [sessionId] (the goal reps the effort rules compare with).
@riverpod
Future<List<SetEntry>> performanceBefore(
  Ref ref,
  int exerciseId,
  int sessionId,
) => ref
    .watch(workoutRepositoryProvider)
    .lastPerformance(exerciseId, beforeSessionId: sessionId);

/// The running rest timer (null = no rest).
@Riverpod(keepAlive: true)
class RestTimerController extends _$RestTimerController {
  @override
  RestTimer? build() => null;

  void start([
    Duration duration = const Duration(seconds: kDefaultRestSeconds),
  ]) => state = RestTimer.start(ref.read(clockProvider).now(), duration);

  void adjust(Duration delta) {
    final current = state;
    if (current == null) return;
    state = current.adjust(delta, ref.read(clockProvider).now());
  }

  void stop() => state = null;
}

/// The stopwatch of a timed set (at most one runs; null = none).
@Riverpod(keepAlive: true)
class SetStopwatchController extends _$SetStopwatchController {
  @override
  SetStopwatch? build() => null;

  void start(int setId) => state = SetStopwatch(
    setId: setId,
    startedAt: ref.read(clockProvider).now(),
  );

  /// Stops the stopwatch of [setId] and returns the elapsed seconds (null
  /// if it was not running for that set).
  int? stop(int setId) {
    final current = state;
    if (current == null || current.setId != setId) return null;
    state = null;
    return current.elapsedSeconds(ref.read(clockProvider).now());
  }

  void cancel() => state = null;
}

/// All user actions of the active workout. Every action writes to the DB
/// immediately; the UI updates through the watched streams.
/// keepAlive: the actions use their [Ref] after awaits; an auto-disposed
/// provider would invalidate it mid-action.
/// A new personal record to celebrate (shown by the workout page).
class RecordCelebrationEvent {
  const RecordCelebrationEvent({
    required this.id,
    required this.exerciseId,
    required this.records,
  });

  /// Increasing id, so two equal records in a row are both shown.
  final int id;
  final int exerciseId;
  final List<SetRecord> records;
}

/// Latest record event (null until the first record).
@Riverpod(keepAlive: true)
class RecordCelebration extends _$RecordCelebration {
  @override
  RecordCelebrationEvent? build() => null;

  void celebrate(int exerciseId, List<SetRecord> records) =>
      state = RecordCelebrationEvent(
        id: (state?.id ?? 0) + 1,
        exerciseId: exerciseId,
        records: records,
      );
}

@Riverpod(keepAlive: true)
WorkoutActions workoutActions(Ref ref) => WorkoutActions(ref);

class WorkoutActions {
  WorkoutActions(this._ref);

  final Ref _ref;

  WorkoutRepository get _repo => _ref.read(workoutRepositoryProvider);
  PlanRepository get _plans => _ref.read(planRepositoryProvider);
  RestTimerController get _rest =>
      _ref.read(restTimerControllerProvider.notifier);
  SetStopwatchController get _stopwatch =>
      _ref.read(setStopwatchControllerProvider.notifier);

  /// Returns the running session or starts a new, empty one.
  Future<int> startOrResume() async {
    final running = await _repo.findRunningSession();
    return running?.id ?? await _repo.startSession();
  }

  /// Starts a new session for a plan day: every exercise of the day is added
  /// in plan order with `targetSets` open sets (see `planPrefill`).
  /// Callers must make sure no other session is running.
  Future<int> startFromPlanDay(int dayId) async {
    final day = await _plans.getDay(dayId);
    if (day == null) throw StateError('Plan day $dayId not found');
    final sessionId = await _repo.startSession(planDayId: dayId);
    final keepSide = await _oneSidedEnabled();
    for (final (i, target) in day.exercises.indexed) {
      final last = await _repo.lastPerformance(
        target.exerciseId,
        excludeSessionId: sessionId,
      );
      await _repo.addPrefilledSets(
        sessionId: sessionId,
        exerciseId: target.exerciseId,
        exercisePosition: i,
        sets: [
          for (final s in planPrefill(
            target,
            last,
            tracking: await _trackingOf(target.exerciseId),
          ))
            keepSide ? s : s.withSide(null),
        ],
      );
    }
    return sessionId;
  }

  /// Adds [exerciseId] prefilled with last time's sets (not yet completed).
  /// Does nothing if the exercise is already part of the session. It is
  /// placed directly behind [after] (default: at the end).
  Future<void> addExercise(
    int sessionId,
    int exerciseId,
    List<SessionExerciseGroup> groups, {
    SessionExerciseGroup? after,
  }) async {
    if (groups.any((g) => g.exerciseId == exerciseId)) return;
    final last = await _repo.lastPerformance(
      exerciseId,
      excludeSessionId: sessionId,
    );
    final tracking = await _trackingOf(exerciseId);
    final keepSide = await _oneSidedEnabled();
    if (after != null) await _repo.makeRoomAfter(sessionId, after.position);
    await _repo.addPrefilledSets(
      sessionId: sessionId,
      exerciseId: exerciseId,
      exercisePosition: after == null
          ? nextExercisePosition(groups)
          : after.position + 1,
      sets: [
        for (final s in initialSetsFor(last, tracking: tracking))
          keepSide ? s : s.withSide(null),
      ],
    );
  }

  /// Last time's side is only taken over while one-sided training is
  /// switched on in the settings.
  Future<bool> _oneSidedEnabled() async =>
      (await _ref.read(settingsRepositoryProvider).get()).oneSided;

  /// Side of one set (null = both sides).
  Future<void> setSide(int setId, TrainedSide? side) =>
      _repo.updateSide(setId, side);

  /// Side of all open sets of an exercise (completed ones stay as they are).
  Future<void> setExerciseSide(
    int sessionId,
    int exerciseId,
    TrainedSide? side,
  ) => _repo.updateOpenSides(sessionId, exerciseId, side);

  Future<ExerciseTracking> _trackingOf(int exerciseId) async =>
      (await _ref.read(exerciseRepositoryProvider).getById(exerciseId))
          ?.tracking ??
      ExerciseTracking.weightReps;

  Future<void> addSet(int sessionId, SessionExerciseGroup group) async {
    final last = await _repo.lastPerformance(
      group.exerciseId,
      excludeSessionId: sessionId,
    );
    final values = nextSetValues(
      group.sets,
      last,
      tracking: await _trackingOf(group.exerciseId),
    );
    await _repo.addSet(
      sessionId: sessionId,
      exerciseId: group.exerciseId,
      exercisePosition: group.position,
      reps: values.reps,
      weight: values.weight,
      durationSeconds: values.durationSeconds,
      distanceMeters: values.distanceMeters,
      side: values.side,
      completed: false,
    );
  }

  /// Ticks a set off (starts the rest timer unless it is switched off in
  /// the settings) or un-ticks it. A completed
  /// working set that beats a personal record is announced via
  /// [recordCelebrationProvider].
  Future<void> setCompleted(SetEntry set, {required bool completed}) async {
    await _repo.setCompleted(set.id, completed: completed);
    if (!completed) return;
    if (!set.isWarmup) {
      final previous = await _ref
          .read(progressRepositoryProvider)
          .bestBefore(
            set.exerciseId,
            excludeSetId: set.id,
            oneSided: set.side != null,
          );
      final records = set.durationSeconds != null
          ? newTimedRecords(
              durationSeconds: set.durationSeconds,
              distanceMeters: set.distanceMeters,
              previous: previous,
            )
          : newRecords(weight: set.weight, reps: set.reps, previous: previous);
      if (records.isNotEmpty) {
        _ref
            .read(recordCelebrationProvider.notifier)
            .celebrate(set.exerciseId, records);
      }
    }
    final prefs = await _ref.read(settingsRepositoryProvider).get();
    // Switched off in the settings: the user times the rests themselves.
    if (!prefs.restTimerEnabled) return;
    // Rest from the plan (if the session was started from a plan day).
    final dayId = (await _repo.getSession(set.sessionId))?.planDayId;
    final planRest = dayId == null
        ? null
        : await _plans.restSecondsFor(dayId, set.exerciseId);
    _rest.start(Duration(seconds: planRest ?? prefs.defaultRestSeconds));
  }

  Future<void> updateValues(int setId, {int? reps, double? weight}) =>
      _repo.updateSet(setId, reps: reps, weight: weight);

  /// Duration (seconds) of a timed set.
  Future<void> updateDuration(int setId, int seconds) =>
      _repo.updateSet(setId, durationSeconds: seconds);

  /// Starts the stopwatch of an open timed set (a running rest ends: the
  /// next set has begun).
  void startStopwatch(SetEntry set) {
    if (set.isCompleted) return;
    _rest.stop();
    _stopwatch.start(set.id);
  }

  /// Stops the stopwatch of [set]: the measured time becomes the set's
  /// duration and the set is ticked off (records, rest timer).
  Future<void> stopStopwatch(SetEntry set) async {
    final seconds = _stopwatch.stop(set.id);
    if (seconds == null) return;
    await _repo.updateSet(set.id, durationSeconds: seconds);
    await setCompleted(set.copyWith(durationSeconds: seconds), completed: true);
  }

  /// Distance of a cardio set (null = not logged).
  Future<void> updateDistance(int setId, int? meters) =>
      _repo.updateDistance(setId, meters);

  /// RPE of a set (null = none).
  Future<void> setRpe(int setId, double? rpe) => _repo.updateRpe(setId, rpe);

  /// Writes a progression suggestion into all open working sets of [group].
  Future<void> applySuggestion(
    SessionExerciseGroup group,
    ProgressionSuggestion suggestion,
  ) async {
    for (final s in group.sets) {
      if (s.isCompleted || s.isWarmup) continue;
      await _repo.updateSet(
        s.id,
        reps: suggestion.reps,
        weight: suggestion.weight,
      );
    }
  }

  /// Adds open warm-up sets in front of the sets of [group].
  Future<void> addWarmupSets(
    int sessionId,
    SessionExerciseGroup group,
    List<({int reps, double weight})> sets,
  ) => _repo.insertWarmupSets(
    sessionId: sessionId,
    exerciseId: group.exerciseId,
    exercisePosition: group.position,
    sets: sets,
    side: group.sets.firstOrNull?.side,
  );

  /// Note of the whole training (empty = none).
  Future<void> setSessionNote(int sessionId, String note) => _repo
      .updateSessionNote(sessionId, note.trim().isEmpty ? null : note.trim());

  Future<void> toggleWarmup(SetEntry set) =>
      _repo.updateSet(set.id, isWarmup: !set.isWarmup);

  Future<void> deleteSet(int setId) {
    if (_ref.read(setStopwatchControllerProvider)?.setId == setId) {
      _stopwatch.cancel();
    }
    return _repo.deleteSet(setId);
  }

  Future<void> removeExercise(int sessionId, int exerciseId) =>
      _repo.removeExerciseFromSession(sessionId, exerciseId);

  /// Advice for the next training (only exercises with rated sets), in
  /// session order. [targetReps] = plan goal per exercise id.
  Future<List<({int exerciseId, ProgressionSuggestion suggestion})>> adviceFor(
    List<SetEntry> sets, {
    required Map<int, Exercise> exercises,
    required Map<int, int?> targetReps,
  }) async {
    final result = <({int exerciseId, ProgressionSuggestion suggestion})>[];
    for (final group in groupSetsByExercise(sets)) {
      final exercise = exercises[group.exerciseId];
      if (exercise == null || exercise.tracking.isTimed) continue;
      final working = [
        for (final s in group.sets)
          if (s.isWorkingSet) s,
      ];
      if (working.isEmpty) continue;
      // Mixed exercises: the kind of the last set decides.
      final oneSided = working.last.side != null;
      final suggestion = adviceAfterTraining(
        sets: setsOfKind(working, oneSided: oneSided),
        equipment: exercise.equipment,
        targetReps: targetReps[group.exerciseId],
        previousSets: setsOfKind(
          await _repo.lastPerformance(
            group.exerciseId,
            beforeSessionId: working.first.sessionId,
          ),
          oneSided: oneSided,
        ),
      );
      if (suggestion != null) {
        result.add((exerciseId: group.exerciseId, suggestion: suggestion));
      }
    }
    return result;
  }

  /// Finishes the workout; open sets are discarded. A workout without any
  /// completed set is deleted instead of saved.
  Future<void> finish(int sessionId, {required bool hasCompletedSets}) async {
    _rest.stop();
    _stopwatch.cancel();
    if (hasCompletedSets) {
      await _repo.finishSession(sessionId);
    } else {
      await _repo.deleteSession(sessionId);
    }
  }

  Future<void> discard(int sessionId) async {
    _rest.stop();
    _stopwatch.cancel();
    await _repo.deleteSession(sessionId);
  }
}
