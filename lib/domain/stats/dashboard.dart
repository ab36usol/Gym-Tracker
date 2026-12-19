import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

/// Totals of finished trainings (running sessions are left out).
class TrainingTotals {
  const TrainingTotals({
    required this.sessions,
    required this.workingSets,
    required this.volume,
    required this.totalDuration,
  });

  final int sessions;
  final int workingSets;
  final double volume;
  final Duration totalDuration;

  Duration get averageDuration =>
      sessions == 0 ? Duration.zero : totalDuration ~/ sessions;
}

TrainingTotals summarizeTrainings(Iterable<SessionOverview> overviews) {
  var sessions = 0;
  var sets = 0;
  var volume = 0.0;
  var duration = Duration.zero;
  for (final o in overviews) {
    final ended = o.session.endedAt;
    if (ended == null) continue;
    sessions++;
    sets += o.workingSets;
    volume += o.volume;
    final d = ended.difference(o.session.startedAt);
    if (!d.isNegative) duration += d;
  }
  return TrainingTotals(
    sessions: sessions,
    workingSets: sets,
    volume: volume,
    totalDuration: duration,
  );
}

/// Number of trainings in one week (Monday = [weekStart]).
class WeekCount {
  const WeekCount(this.weekStart, this.sessions);

  final DateTime weekStart;
  final int sessions;

  @override
  bool operator ==(Object other) =>
      other is WeekCount &&
      other.weekStart == weekStart &&
      other.sessions == sessions;

  @override
  int get hashCode => Object.hash(weekStart, sessions);

  @override
  String toString() => 'WeekCount($weekStart, $sessions)';
}

/// Trainings per week for the last [weeks] weeks (oldest first, the current
/// week last; empty weeks included).
List<WeekCount> sessionsPerWeek(
  Iterable<DateTime> sessionDays, {
  required DateTime now,
  int weeks = 12,
}) {
  final current = startOfWeek(now);
  final counts = <DateTime, int>{};
  for (final day in sessionDays) {
    final week = startOfWeek(day);
    counts[week] = (counts[week] ?? 0) + 1;
  }
  final result = <WeekCount>[];
  for (var i = weeks - 1; i >= 0; i--) {
    final week = DateTime(current.year, current.month, current.day - 7 * i);
    result.add(WeekCount(week, counts[week] ?? 0));
  }
  return result;
}

/// Consecutive weeks with at least one training, counted back from the
/// current week. A current week without training does not break the streak
/// yet (it is still running); counting then starts at last week.
int weekStreak(Iterable<DateTime> sessionDays, DateTime now) {
  final weeks = {for (final d in sessionDays) startOfWeek(d)};
  var week = startOfWeek(now);
  if (!weeks.contains(week)) {
    week = DateTime(week.year, week.month, week.day - 7);
  }
  var streak = 0;
  while (weeks.contains(week)) {
    streak++;
    week = DateTime(week.year, week.month, week.day - 7);
  }
  return streak;
}

/// Working sets per muscle: primary muscle 1 set, secondary 0.5.
/// Sorted descending (ties by muscle order).
List<(MuscleId, double)> setsPerMuscle(
  Map<int, num> setsByExercise,
  Map<int, Map<MuscleId, MuscleRole>> musclesByExercise,
) {
  final totals = <MuscleId, double>{};
  for (final MapEntry(key: exerciseId, value: sets) in setsByExercise.entries) {
    final muscles = musclesByExercise[exerciseId] ?? const {};
    for (final MapEntry(key: muscle, value: role) in muscles.entries) {
      final share = role == MuscleRole.primary ? 1.0 : 0.5;
      totals[muscle] = (totals[muscle] ?? 0) + sets * share;
    }
  }
  final list = [for (final e in totals.entries) (e.key, e.value)]
    ..sort((a, b) {
      final byValue = b.$2.compareTo(a.$2);
      return byValue != 0 ? byValue : a.$1.index.compareTo(b.$1.index);
    });
  return list;
}

/// How often an exercise was trained in a period.
class ExerciseUsage {
  const ExerciseUsage({
    required this.exerciseId,
    required this.sessions,
    required this.workingSets,
    num? weightedSets,
  }) : weightedSets = weightedSets ?? workingSets;

  final int exerciseId;
  final int sessions;
  final int workingSets;

  /// Like [workingSets], but one-sided sets count half (muscle statistics).
  final num weightedSets;
}

/// The [limit] most trained exercises (by sessions, then sets).
List<ExerciseUsage> topExercises(
  Iterable<ExerciseUsage> usage, {
  int limit = 5,
}) =>
    (usage.toList()..sort((a, b) {
          final bySessions = b.sessions.compareTo(a.sessions);
          if (bySessions != 0) return bySessions;
          final bySets = b.workingSets.compareTo(a.workingSets);
          return bySets != 0 ? bySets : a.exerciseId.compareTo(b.exerciseId);
        }))
        .take(limit)
        .toList();
