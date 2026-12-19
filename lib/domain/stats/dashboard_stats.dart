import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/stats/dashboard.dart';
import 'package:gym_tracker/domain/stats/enjoyer.dart';

/// Weeks shown in the "Trainings pro Woche" chart.
const int kDashboardWeeks = 12;

/// Everything the "Übersicht" view (and its share image) shows for one
/// range: computed once by [computeDashboardStats].
class DashboardStats {
  const DashboardStats({
    required this.range,
    required this.from,
    required this.to,
    required this.totals,
    required this.streakWeeks,
    required this.weeks,
    required this.muscleSets,
    required this.usage,
    required this.enjoyer,
  });

  final ProgressRange range;

  /// First day of the period: range start, or the first training for
  /// [ProgressRange.all] (null without any training).
  final DateTime? from;

  /// Today (local midnight).
  final DateTime to;

  /// Finished trainings in the range.
  final TrainingTotals totals;

  /// Week streak (independent of the range).
  final int streakWeeks;

  /// Trainings per week, last [kDashboardWeeks] weeks (independent of the
  /// range).
  final List<WeekCount> weeks;

  /// Weighted sets per muscle in the range, sorted descending.
  final List<(MuscleId, double)> muscleSets;

  /// Exercise usage in the range.
  final List<ExerciseUsage> usage;

  final EnjoyerAnalysis enjoyer;

  /// Muscle-map intensity: sets relative to the most trained muscle.
  Map<MuscleId, double> get muscleIntensities {
    if (muscleSets.isEmpty) return const {};
    final max = muscleSets.first.$2;
    return {for (final (m, sets) in muscleSets) m: max <= 0 ? 0 : sets / max};
  }
}

/// Computes [DashboardStats] for [range] at [now].
///
/// [overviews] = all sessions (running ones are ignored by the totals and
/// the streak), [usage] = exercise usage of the same [range].
DashboardStats computeDashboardStats({
  required List<SessionOverview> overviews,
  required ProgressRange range,
  required DateTime now,
  required List<ExerciseUsage> usage,
  required Map<int, String> exerciseNames,
  required Map<int, Map<MuscleId, MuscleRole>> exerciseMuscles,
}) {
  final since = range.since(now);
  final inRange = [
    for (final o in overviews)
      if (since == null || !o.session.date.isBefore(since)) o,
  ];
  final finishedDays = [
    for (final o in overviews)
      if (o.session.endedAt != null) o.session.date,
  ];
  final totals = summarizeTrainings(inRange);
  final muscles = setsPerMuscle({
    for (final u in usage) u.exerciseId: u.weightedSets,
  }, exerciseMuscles);
  DateTime? first;
  for (final d in finishedDays) {
    if (first == null || d.isBefore(first)) first = d;
  }
  return DashboardStats(
    range: range,
    from: since ?? first,
    to: dateOnly(now),
    totals: totals,
    streakWeeks: weekStreak(finishedDays, now),
    weeks: sessionsPerWeek(finishedDays, now: now, weeks: kDashboardWeeks),
    muscleSets: muscles,
    usage: usage,
    enjoyer: analyzeEnjoyer(
      sessions: totals.sessions,
      muscleSets: muscles,
      usage: usage,
      exerciseNames: exerciseNames,
    ),
  );
}
