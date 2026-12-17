import 'package:flutter/services.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/exercises/exercise.dart';
import 'package:gym_tracker/domain/exercises/exercise_filter.dart';
import 'package:gym_tracker/domain/exercises/exercise_guide.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'exercise_providers.g.dart';

/// Current search/filter of the exercise library.
class ExerciseFilterState {
  const ExerciseFilterState({
    this.query = '',
    this.muscle,
    this.equipment,
    this.includeArchived = false,
  });

  final String query;
  final MuscleId? muscle;
  final Equipment? equipment;
  final bool includeArchived;

  bool get hasFilters => muscle != null || equipment != null;
}

@Riverpod(keepAlive: true)
class ExerciseFilter extends _$ExerciseFilter {
  @override
  ExerciseFilterState build() => const ExerciseFilterState();

  void setQuery(String query) => state = ExerciseFilterState(
    query: query,
    muscle: state.muscle,
    equipment: state.equipment,
    includeArchived: state.includeArchived,
  );

  void setMuscle(MuscleId? muscle) => state = ExerciseFilterState(
    query: state.query,
    muscle: muscle,
    equipment: state.equipment,
    includeArchived: state.includeArchived,
  );

  void setEquipment(Equipment? equipment) => state = ExerciseFilterState(
    query: state.query,
    muscle: state.muscle,
    equipment: equipment,
    includeArchived: state.includeArchived,
  );

  void setIncludeArchived({required bool value}) => state = ExerciseFilterState(
    query: state.query,
    muscle: state.muscle,
    equipment: state.equipment,
    includeArchived: value,
  );

  void clearFilters() => state = ExerciseFilterState(
    query: state.query,
    includeArchived: state.includeArchived,
  );
}

/// All exercises incl. archived ones (filtering happens below).
@riverpod
Stream<List<Exercise>> allExercises(Ref ref) =>
    ref.watch(exerciseRepositoryProvider).watchAll(includeArchived: true);

@riverpod
AsyncValue<List<Exercise>> filteredExercises(Ref ref) {
  final filter = ref.watch(exerciseFilterProvider);
  return ref
      .watch(allExercisesProvider)
      .whenData(
        (all) => filterExercises(
          all,
          query: filter.query,
          muscle: filter.muscle,
          equipment: filter.equipment,
          includeArchived: filter.includeArchived,
        ),
      );
}

@riverpod
Stream<Exercise?> exerciseById(Ref ref, int id) =>
    ref.watch(exerciseRepositoryProvider).watchById(id);

/// Built-in guides keyed by seed key (loaded once from the asset).
@Riverpod(keepAlive: true)
Future<Map<String, ExerciseGuide>> exerciseGuides(Ref ref) async =>
    parseExerciseGuides(await rootBundle.loadString(kExerciseGuideAsset));

@riverpod
Stream<PersonalRecords> exerciseRecords(Ref ref, int id) =>
    ref.watch(progressRepositoryProvider).watchPersonalRecords(id);

@riverpod
Stream<List<ExerciseHistoryEntry>> exerciseHistory(Ref ref, int id) =>
    ref.watch(workoutRepositoryProvider).watchExerciseHistory(id);
