import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/stats/dashboard.dart';

/// Finished trainings in the period needed before titles are awarded.
const int kEnjoyerMinSessions = 3;

/// At most this many tied favourites share one title ("Brust & Bizeps").
const int kEnjoyerMaxTied = 2;

/// Short muscle names for the title ("Trapez Enjoyer" instead of
/// "Oberer Rücken / Trapez Enjoyer").
String enjoyerMuscleName(MuscleId muscle) => switch (muscle) {
  MuscleId.frontDelts || MuscleId.sideDelts => 'Schulter',
  MuscleId.rearDelts => 'Hintere Schulter',
  MuscleId.obliques => 'Seitbauch',
  MuscleId.traps => 'Trapez',
  MuscleId.lats => 'Lat',
  _ => muscle.label,
};

/// Exercise name without a trailing qualifier in brackets
/// ("Bizepscurls (Langhantel)" → "Bizepscurls").
String enjoyerExerciseName(String name) {
  final stripped = name.replaceFirst(RegExp(r'\s*\([^)]*\)\s*$'), '').trim();
  return stripped.isEmpty ? name.trim() : stripped;
}

String _title(Iterable<String> names) {
  final unique = <String>[];
  for (final n in names) {
    if (!unique.contains(n)) unique.add(n);
  }
  return '${unique.join(' & ')} Enjoyer';
}

/// Most trained muscle(s) of the period.
class MuscleEnjoyer {
  const MuscleEnjoyer({
    required this.muscles,
    required this.sets,
    required this.share,
  });

  /// One muscle, or several with exactly the same amount (tie).
  final List<MuscleId> muscles;

  /// Weighted sets of each favourite (primary 1, secondary 0.5).
  final double sets;

  /// [sets] relative to all weighted muscle sets (0..1).
  final double share;

  String get title => _title(muscles.map(enjoyerMuscleName));
}

/// Most trained exercise(s) of the period.
class ExerciseEnjoyer {
  const ExerciseEnjoyer({
    required this.exerciseIds,
    required this.names,
    required this.sessions,
    required this.workingSets,
  });

  /// One exercise, or several with the same sessions and sets (tie).
  final List<int> exerciseIds;
  final List<String> names;
  final int sessions;
  final int workingSets;

  String get title => _title(names.map(enjoyerExerciseName));
}

/// Result of [analyzeEnjoyer].
class EnjoyerAnalysis {
  const EnjoyerAnalysis({this.muscle, this.exercise, this.missingSessions = 0});

  final MuscleEnjoyer? muscle;
  final ExerciseEnjoyer? exercise;

  /// Trainings still needed before any title is shown (0 = enough data).
  final int missingSessions;

  bool get hasTitle => muscle != null || exercise != null;
}

/// Favourite muscle and exercise ("Bizeps Enjoyer") of a period.
///
/// [sessions] = finished trainings in the period, [muscleSets] = result of
/// [setsPerMuscle] (sorted descending), [usage] = exercise usage of the same
/// period, [exerciseNames] by exercise id. Below [minSessions] trainings no
/// title is awarded. Exact ties share the title (at most [kEnjoyerMaxTied]);
/// further ties are decided by muscle order / exercise id.
EnjoyerAnalysis analyzeEnjoyer({
  required int sessions,
  required List<(MuscleId, double)> muscleSets,
  required Iterable<ExerciseUsage> usage,
  required Map<int, String> exerciseNames,
  int minSessions = kEnjoyerMinSessions,
}) {
  if (sessions < minSessions) {
    return EnjoyerAnalysis(missingSessions: minSessions - sessions);
  }
  return EnjoyerAnalysis(
    muscle: _muscleEnjoyer(muscleSets),
    exercise: _exerciseEnjoyer(usage, exerciseNames),
  );
}

MuscleEnjoyer? _muscleEnjoyer(List<(MuscleId, double)> muscleSets) {
  if (muscleSets.isEmpty || muscleSets.first.$2 <= 0) return null;
  final best = muscleSets.first.$2;
  final total = muscleSets.fold(0.0, (sum, m) => sum + m.$2);
  final tied = [
    for (final (muscle, sets) in muscleSets)
      if ((sets - best).abs() < 1e-9) muscle,
  ];
  return MuscleEnjoyer(
    muscles: tied.take(kEnjoyerMaxTied).toList(),
    sets: best,
    share: best / total,
  );
}

ExerciseEnjoyer? _exerciseEnjoyer(
  Iterable<ExerciseUsage> usage,
  Map<int, String> exerciseNames,
) {
  final ranked = topExercises(
    usage.where(
      (u) => u.workingSets > 0 && exerciseNames.containsKey(u.exerciseId),
    ),
    limit: kEnjoyerMaxTied,
  );
  if (ranked.isEmpty) return null;
  final best = ranked.first;
  final tied = [
    for (final u in ranked)
      if (u.sessions == best.sessions && u.workingSets == best.workingSets) u,
  ];
  return ExerciseEnjoyer(
    exerciseIds: [for (final u in tied) u.exerciseId],
    names: [for (final u in tied) exerciseNames[u.exerciseId]!],
    sessions: best.sessions,
    workingSets: best.workingSets,
  );
}
