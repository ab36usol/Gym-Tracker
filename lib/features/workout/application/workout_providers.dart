import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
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

/// All user actions of the active workout. Every action writes to the DB
/// immediately; the UI updates through the watched streams.
/// keepAlive: the actions use their [Ref] after awaits; an auto-disposed
/// provider would invalidate it mid-action.
@Riverpod(keepAlive: true)
WorkoutActions workoutActions(Ref ref) => WorkoutActions(ref);

class WorkoutActions {
  WorkoutActions(this._ref);

  final Ref _ref;

  WorkoutRepository get _repo => _ref.read(workoutRepositoryProvider);
  RestTimerController get _rest =>
      _ref.read(restTimerControllerProvider.notifier);

  /// Returns the running session or starts a new, empty one.
  Future<int> startOrResume() async {
    final running = await _repo.findRunningSession();
    return running?.id ?? await _repo.startSession();
  }

  /// Adds [exerciseId] prefilled with last time's sets (not yet completed).
  /// Does nothing if the exercise is already part of the session.
  Future<void> addExercise(
    int sessionId,
    int exerciseId,
    List<SessionExerciseGroup> groups,
  ) async {
    if (groups.any((g) => g.exerciseId == exerciseId)) return;
    final last = await _repo.lastPerformance(
      exerciseId,
      excludeSessionId: sessionId,
    );
    await _repo.addPrefilledSets(
      sessionId: sessionId,
      exerciseId: exerciseId,
      exercisePosition: nextExercisePosition(groups),
      sets: initialSetsFor(last),
    );
  }

  Future<void> addSet(int sessionId, SessionExerciseGroup group) async {
    final last = await _repo.lastPerformance(
      group.exerciseId,
      excludeSessionId: sessionId,
    );
    final values = nextSetValues(group.sets, last);
    await _repo.addSet(
      sessionId: sessionId,
      exerciseId: group.exerciseId,
      exercisePosition: group.position,
      reps: values.reps,
      weight: values.weight,
      completed: false,
    );
  }

  /// Ticks a set off (starts the rest timer) or un-ticks it.
  Future<void> setCompleted(SetEntry set, {required bool completed}) async {
    await _repo.setCompleted(set.id, completed: completed);
    if (completed) _rest.start();
  }

  Future<void> updateValues(int setId, {int? reps, double? weight}) =>
      _repo.updateSet(setId, reps: reps, weight: weight);

  Future<void> toggleWarmup(SetEntry set) =>
      _repo.updateSet(set.id, isWarmup: !set.isWarmup);

  Future<void> deleteSet(int setId) => _repo.deleteSet(setId);

  Future<void> removeExercise(int sessionId, int exerciseId) =>
      _repo.removeExerciseFromSession(sessionId, exerciseId);

  /// Finishes the workout; open sets are discarded. A workout without any
  /// completed set is deleted instead of saved.
  Future<void> finish(int sessionId, {required bool hasCompletedSets}) async {
    _rest.stop();
    if (hasCompletedSets) {
      await _repo.finishSession(sessionId);
    } else {
      await _repo.deleteSession(sessionId);
    }
  }

  Future<void> discard(int sessionId) async {
    _rest.stop();
    await _repo.deleteSession(sessionId);
  }
}
