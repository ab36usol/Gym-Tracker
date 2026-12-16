import 'dart:math' as math;

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:gym_tracker/domain/calculations/strength.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';

part 'progress.freezed.dart';

/// Aggregated working sets of ONE exercise within ONE session.
@freezed
abstract class SessionExerciseSummary with _$SessionExerciseSummary {
  const factory SessionExerciseSummary({
    required int sessionId,
    required DateTime date,
    required double maxWeight,
    required double bestEstimatedOneRepMax,
    required double volume,
    required int workingSets,
  }) = _SessionExerciseSummary;
}

/// One data point of the progress charts.
@freezed
abstract class WeeklyProgress with _$WeeklyProgress {
  const factory WeeklyProgress({
    /// Monday (local midnight) of the week.
    required DateTime weekStart,
    required double maxWeight,
    required double bestEstimatedOneRepMax,
    required double volume,
    required int sessions,
    required int workingSets,
  }) = _WeeklyProgress;
}

/// Summarizes raw sets of one exercise in one session.
/// Callers pass only working sets (completed, no warm-ups).
SessionExerciseSummary summarizeSession({
  required int sessionId,
  required DateTime date,
  required Iterable<({int reps, double weight})> sets,
}) {
  var maxWeight = 0.0;
  var best1rm = 0.0;
  var count = 0;
  for (final s in sets) {
    count++;
    maxWeight = math.max(maxWeight, s.weight);
    best1rm = math.max(best1rm, estimatedOneRepMax(s.weight, s.reps));
  }
  return SessionExerciseSummary(
    sessionId: sessionId,
    date: dateOnly(date),
    maxWeight: maxWeight,
    bestEstimatedOneRepMax: best1rm,
    volume: totalVolume(sets),
    workingSets: count,
  );
}

/// Groups session summaries into ISO weeks (Monday start), sorted ascending.
/// Weight/1RM take the weekly maximum, volume and counts are summed.
List<WeeklyProgress> aggregateWeekly(
  Iterable<SessionExerciseSummary> summaries,
) {
  final byWeek = <DateTime, WeeklyProgress>{};
  for (final s in summaries) {
    final week = startOfWeek(s.date);
    final current = byWeek[week];
    byWeek[week] = current == null
        ? WeeklyProgress(
            weekStart: week,
            maxWeight: s.maxWeight,
            bestEstimatedOneRepMax: s.bestEstimatedOneRepMax,
            volume: s.volume,
            sessions: 1,
            workingSets: s.workingSets,
          )
        : current.copyWith(
            maxWeight: math.max(current.maxWeight, s.maxWeight),
            bestEstimatedOneRepMax: math.max(
              current.bestEstimatedOneRepMax,
              s.bestEstimatedOneRepMax,
            ),
            volume: current.volume + s.volume,
            sessions: current.sessions + 1,
            workingSets: current.workingSets + s.workingSets,
          );
  }
  return byWeek.values.toList()
    ..sort((a, b) => a.weekStart.compareTo(b.weekStart));
}

/// Selectable chart ranges.
enum ProgressRange {
  fourWeeks('4 Wochen'),
  threeMonths('3 Monate'),
  oneYear('1 Jahr'),
  all('Alles');

  const ProgressRange(this.label);

  final String label;

  /// First day included for [now], or `null` for [all].
  DateTime? since(DateTime now) {
    final today = dateOnly(now);
    return switch (this) {
      fourWeeks => DateTime(today.year, today.month, today.day - 7 * 4),
      threeMonths => DateTime(today.year, today.month - 3, today.day),
      oneYear => DateTime(today.year - 1, today.month, today.day),
      all => null,
    };
  }
}

/// Value shown in the progress chart.
enum ProgressMetric {
  oneRepMax('Geschätztes 1RM'),
  maxWeight('Max. Gewicht'),
  volume('Volumen');

  const ProgressMetric(this.label);

  final String label;

  double of(WeeklyProgress w) => switch (this) {
    oneRepMax => w.bestEstimatedOneRepMax,
    maxWeight => w.maxWeight,
    volume => w.volume,
  };
}

/// One point of the progress chart.
class ChartPoint {
  const ChartPoint({
    required this.x,
    required this.y,
    required this.weekStart,
    required this.isRecord,
  });

  /// Weeks since the first data point (gaps stay visible).
  final double x;
  final double y;
  final DateTime weekStart;

  /// Higher than every earlier point of the series.
  final bool isRecord;
}

/// Chart points for [metric]; weeks without a value (e.g. bodyweight sets
/// for weight metrics) are left out.
List<ChartPoint> chartPoints(
  List<WeeklyProgress> weeks,
  ProgressMetric metric,
) {
  final valid = [
    for (final w in weeks)
      if (metric.of(w) > 0) w,
  ];
  if (valid.isEmpty) return const [];
  final first = valid.first.weekStart;
  final values = [for (final w in valid) metric.of(w)];
  final records = newRecordFlags(values);
  return [
    for (final (i, w) in valid.indexed)
      ChartPoint(
        x: daysBetween(first, w.weekStart) / 7,
        y: values[i],
        weekStart: w.weekStart,
        isRecord: records[i],
      ),
  ];
}

/// For each value: is it a new record, i.e. strictly greater than every
/// earlier value (the first positive value counts as a record)?
List<bool> newRecordFlags(List<double> values) {
  final flags = <bool>[];
  var best = 0.0;
  for (final v in values) {
    final isRecord = v > best;
    if (isRecord) best = v;
    flags.add(isRecord);
  }
  return flags;
}

/// An exercise with at least one working set, for the progress picker.
@freezed
abstract class TrainedExercise with _$TrainedExercise {
  const factory TrainedExercise({
    required int exerciseId,
    required DateTime lastTrained,
    required int sessionCount,
  }) = _TrainedExercise;
}

/// Best values ever for one exercise (personal records).
@freezed
abstract class PersonalRecords with _$PersonalRecords {
  const factory PersonalRecords({
    SessionExerciseSummary? heaviestWeight,
    SessionExerciseSummary? bestEstimatedOneRepMax,
    SessionExerciseSummary? highestVolume,
  }) = _PersonalRecords;
}

/// Picks the record sessions. On ties the earliest session wins (the record
/// was set first there).
PersonalRecords personalRecords(Iterable<SessionExerciseSummary> summaries) {
  final sorted = summaries.toList()..sort((a, b) => a.date.compareTo(b.date));
  SessionExerciseSummary? best(double Function(SessionExerciseSummary) value) {
    SessionExerciseSummary? result;
    for (final s in sorted) {
      if (value(s) <= 0) continue;
      if (result == null || value(s) > value(result)) result = s;
    }
    return result;
  }

  return PersonalRecords(
    heaviestWeight: best((s) => s.maxWeight),
    bestEstimatedOneRepMax: best((s) => s.bestEstimatedOneRepMax),
    highestVolume: best((s) => s.volume),
  );
}
