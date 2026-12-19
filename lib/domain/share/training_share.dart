import 'package:gym_tracker/domain/calculations/records.dart';
import 'package:gym_tracker/domain/calculations/strength.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';
import 'package:gym_tracker/domain/workout/workout_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

/// Exercises shown on the share image; the rest is summed up as "+ N".
const int kShareMaxExercises = 7;

/// Exercises with records shown on the share image (one line each).
const int kShareMaxRecordLines = 3;

/// One exercise of a shared training.
class ShareExercise {
  const ShareExercise({
    required this.exerciseId,
    required this.name,
    required this.workingSets,
    required this.bestSet,
  });

  final int exerciseId;
  final String name;
  final int workingSets;

  /// Strongest working set (highest e1RM; bodyweight: most reps; timed:
  /// farthest, then longest).
  final SetEntry bestSet;
}

/// A personal record set in the shared training.
class ShareRecord {
  const ShareRecord({required this.exerciseName, required this.record});

  final String exerciseName;
  final SetRecord record;
}

/// Everything the share image shows about one finished training.
class TrainingShareSummary {
  const TrainingShareSummary({
    required this.title,
    required this.date,
    required this.duration,
    required this.workingSets,
    required this.volume,
    required this.exercises,
    required this.records,
    required this.musclesByExercise,
    this.oneSided = const {},
  });

  /// Plan day name or "Training".
  final String title;
  final DateTime date;
  final Duration duration;
  final int workingSets;
  final double volume;

  /// In session order; only exercises with working sets.
  final List<ShareExercise> exercises;
  final List<ShareRecord> records;

  /// Input for `muscleHeatmapIntensity` (trained exercises only).
  final Map<int, Map<MuscleId, MuscleRole>> musclesByExercise;

  /// Muscles trained on one side only.
  final Map<MuscleId, TrainedSide> oneSided;

  /// Records grouped by exercise (in session order), one line each.
  List<(String, List<SetRecord>)> get recordLines {
    final lines = <String, List<SetRecord>>{};
    for (final r in records) {
      (lines[r.exerciseName] ??= []).add(r.record);
    }
    return [for (final e in lines.entries) (e.key, e.value)];
  }

  /// Exercises on the image and how many are left out.
  List<ShareExercise> get shownExercises =>
      exercises.take(kShareMaxExercises).toList();
  int get hiddenExercises => exercises.length > kShareMaxExercises
      ? exercises.length - kShareMaxExercises
      : 0;
}

/// Builds the share summary of a finished training.
///
/// [previousBest] = best values per exercise from trainings BEFORE this one
/// (exercises without history: no entry → no records, like the in-workout
/// celebration); one-sided sets are compared with [previousBestOneSided].
/// [exerciseNames] / [exerciseMuscles] by exercise id.
TrainingShareSummary summarizeTrainingForShare({
  required WorkoutSessionDetails details,
  required DateTime now,
  required Map<int, String> exerciseNames,
  required Map<int, Map<MuscleId, MuscleRole>> exerciseMuscles,
  required Map<int, PreviousBest> previousBest,
  Map<int, PreviousBest> previousBestOneSided = const {},
  String? planDayName,
}) {
  final session = details.session;
  final exercises = <ShareExercise>[];
  final records = <ShareRecord>[];
  for (final group in groupSetsByExercise(details.sets)) {
    final working = group.sets.where((s) => s.isWorkingSet).toList();
    if (working.isEmpty) continue;
    final name = exerciseNames[group.exerciseId] ?? 'Übung';
    exercises.add(
      ShareExercise(
        exerciseId: group.exerciseId,
        name: name,
        workingSets: working.length,
        bestSet: bestSetOf(working),
      ),
    );
    List<SetEntry> ofKind({required bool oneSided}) => [
      for (final s in working)
        if ((s.side != null) == oneSided) s,
    ];
    final id = group.exerciseId;
    for (final r in [
      ...sessionRecords(ofKind(oneSided: false), previousBest[id]),
      ...sessionRecords(ofKind(oneSided: true), previousBestOneSided[id]),
    ]) {
      records.add(ShareRecord(exerciseName: name, record: r));
    }
  }
  final totals = sessionTotals(details.sets);
  final trainedMuscles = {
    for (final e in exercises) e.exerciseId: ?exerciseMuscles[e.exerciseId],
  };
  final sides = <int, Set<TrainedSide?>>{};
  for (final s in details.sets) {
    if (s.isWorkingSet) (sides[s.exerciseId] ??= {}).add(s.side);
  }
  return TrainingShareSummary(
    title: planDayName ?? 'Training',
    date: session.date,
    duration: session.durationAt(now),
    workingSets: totals.completedSets,
    volume: totals.volume,
    exercises: exercises,
    records: records,
    musclesByExercise: trainedMuscles,
    oneSided: oneSidedMuscles(trainedMuscles, sides),
  );
}

/// Strongest set: highest estimated 1RM, ties → heavier weight, then more
/// reps. Bodyweight sets (0 kg) compare by reps. Timed sets: farthest
/// distance, then longest duration.
SetEntry bestSetOf(List<SetEntry> sets) {
  assert(sets.isNotEmpty, 'needs at least one set');
  if (sets.every((s) => s.durationSeconds != null)) {
    return sets.reduce((best, s) {
      final byDistance = (s.distanceMeters ?? 0).compareTo(
        best.distanceMeters ?? 0,
      );
      if (byDistance != 0) return byDistance > 0 ? s : best;
      return s.durationSeconds! > best.durationSeconds! ? s : best;
    });
  }
  double score(SetEntry s) =>
      s.weight > 0 ? estimatedOneRepMax(s.weight, s.reps) : 0;
  return sets.reduce((best, s) {
    final byScore = score(s).compareTo(score(best));
    if (byScore != 0) return byScore > 0 ? s : best;
    final byWeight = s.weight.compareTo(best.weight);
    if (byWeight != 0) return byWeight > 0 ? s : best;
    return s.reps > best.reps ? s : best;
  });
}

/// Records of one exercise in a training: the heaviest set may set a weight
/// record, the strongest set an e1RM record (same rules as [newRecords]).
List<SetRecord> sessionRecords(
  List<SetEntry> workingSets,
  PreviousBest? previous,
) {
  if (previous == null || workingSets.isEmpty) return const [];
  if (workingSets.any((s) => s.durationSeconds != null)) {
    int maxOf(int? Function(SetEntry) value) =>
        workingSets.fold(0, (m, s) => (value(s) ?? 0) > m ? value(s)! : m);
    return newTimedRecords(
      durationSeconds: maxOf((s) => s.durationSeconds),
      distanceMeters: maxOf((s) => s.distanceMeters),
      previous: previous,
    );
  }
  final heaviest = workingSets.reduce((a, b) => b.weight > a.weight ? b : a);
  final strongest = bestSetOf(workingSets);
  return [
    ...newRecords(
      weight: heaviest.weight,
      reps: heaviest.reps,
      previous: previous,
    ).where((r) => r.kind == RecordKind.weight),
    ...newRecords(
      weight: strongest.weight,
      reps: strongest.reps,
      previous: previous,
    ).where((r) => r.kind == RecordKind.oneRepMax),
  ];
}
