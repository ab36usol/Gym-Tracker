import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

/// Totals of all workouts of one day.
class DaySummary {
  const DaySummary({
    required this.sessions,
    required this.duration,
    required this.workingSets,
    required this.volume,
    required this.hasRunningSession,
  });

  static const DaySummary empty = DaySummary(
    sessions: 0,
    duration: Duration.zero,
    workingSets: 0,
    volume: 0,
    hasRunningSession: false,
  );

  final int sessions;

  /// Sum of session durations; a running session counts until [now].
  final Duration duration;
  final int workingSets;
  final double volume;
  final bool hasRunningSession;
}

/// Adds up the sessions of one day. Running sessions count until [now].
DaySummary summarizeDay(
  Iterable<SessionOverview> sessions, {
  required DateTime now,
}) {
  var duration = Duration.zero;
  var sets = 0;
  var volume = 0.0;
  var count = 0;
  var running = false;
  for (final o in sessions) {
    final s = o.session;
    final end = s.endedAt ?? now;
    if (s.endedAt == null) running = true;
    final d = end.difference(s.startedAt);
    if (!d.isNegative) duration += d;
    sets += o.workingSets;
    volume += o.volume;
    count++;
  }
  return DaySummary(
    sessions: count,
    duration: duration,
    workingSets: sets,
    volume: volume,
    hasRunningSession: running,
  );
}

/// Muscles by load, highest first (ties in [MuscleId] order); zero loads
/// are left out.
List<({MuscleId muscle, double points})> rankMuscleLoad(
  Map<MuscleId, double> points,
) =>
    [
      for (final MapEntry(:key, :value) in points.entries)
        if (value > 0) (muscle: key, points: value),
    ]..sort(
      (a, b) => a.points != b.points
          ? b.points.compareTo(a.points)
          : a.muscle.index.compareTo(b.muscle.index),
    );
