import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/stats/dashboard.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

void main() {
  // Wednesday, 16.12.2026 (week starts Monday 14.12.).
  final now = DateTime(2026, 12, 16, 18);

  SessionOverview overview(
    DateTime start, {
    Duration? duration = const Duration(hours: 1),
    int sets = 10,
    double volume = 1000,
  }) => SessionOverview(
    session: WorkoutSession(
      id: start.millisecondsSinceEpoch,
      date: DateTime(start.year, start.month, start.day),
      startedAt: start,
      endedAt: duration == null ? null : start.add(duration),
    ),
    workingSets: sets,
    volume: volume,
  );

  test('summarizeTrainings counts finished sessions only', () {
    final totals = summarizeTrainings([
      overview(DateTime(2026, 12, 14, 18)),
      overview(
        DateTime(2026, 12, 15, 18),
        duration: const Duration(minutes: 30),
        sets: 6,
        volume: 500,
      ),
      overview(DateTime(2026, 12, 16, 17), duration: null), // running
    ]);
    expect(totals.sessions, 2);
    expect(totals.workingSets, 16);
    expect(totals.volume, 1500);
    expect(totals.totalDuration, const Duration(minutes: 90));
    expect(totals.averageDuration, const Duration(minutes: 45));
    expect(summarizeTrainings([]).averageDuration, Duration.zero);
  });

  test('sessionsPerWeek includes empty weeks, current week last', () {
    final weeks = sessionsPerWeek(
      [
        DateTime(2026, 12, 14),
        DateTime(2026, 12, 16),
        DateTime(2026, 11, 30),
        DateTime(2025, 1, 1), // too old
      ],
      now: now,
      weeks: 4,
    );
    expect(weeks, [
      WeekCount(DateTime(2026, 11, 23), 0),
      WeekCount(DateTime(2026, 11, 30), 1),
      WeekCount(DateTime(2026, 12, 7), 0),
      WeekCount(DateTime(2026, 12, 14), 2),
    ]);
  });

  group('weekStreak', () {
    test('counts consecutive weeks including the current one', () {
      expect(
        weekStreak([
          DateTime(2026, 12, 15),
          DateTime(2026, 12, 8),
          DateTime(2026, 12, 1),
          DateTime(2026, 11, 17), // gap in the week of 23.11.
        ], now),
        3,
      );
    });

    test('an untrained current week does not break the streak yet', () {
      expect(
        weekStreak([DateTime(2026, 12, 8), DateTime(2026, 12, 2)], now),
        2,
      );
    });

    test('no training last week and this week: no streak', () {
      expect(weekStreak([DateTime(2026, 11, 30)], now), 0);
      expect(weekStreak([], now), 0);
    });
  });

  test('setsPerMuscle: primary 1, secondary 0.5, sorted', () {
    final result = setsPerMuscle(
      {1: 4, 2: 6},
      {
        1: {
          MuscleId.chest: MuscleRole.primary,
          MuscleId.triceps: MuscleRole.secondary,
        },
        2: {MuscleId.triceps: MuscleRole.primary},
      },
    );
    expect(result, [(MuscleId.triceps, 8.0), (MuscleId.chest, 4.0)]);
  });

  test('topExercises: by sessions, then sets', () {
    final top = topExercises([
      const ExerciseUsage(exerciseId: 1, sessions: 2, workingSets: 6),
      const ExerciseUsage(exerciseId: 2, sessions: 5, workingSets: 15),
      const ExerciseUsage(exerciseId: 3, sessions: 2, workingSets: 9),
    ], limit: 2);
    expect(top.map((u) => u.exerciseId), [2, 3]);
  });
}
