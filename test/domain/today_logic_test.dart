import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/calendar/calendar_models.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/today/today_logic.dart';
import 'package:gym_tracker/domain/workout/workout_models.dart';

SessionOverview _o(
  DateTime start, {
  DateTime? end,
  int sets = 3,
  double volume = 1000,
}) => SessionOverview(
  session: WorkoutSession(
    id: start.hour,
    date: DateTime(start.year, start.month, start.day),
    startedAt: start,
    endedAt: end,
  ),
  workingSets: sets,
  volume: volume,
);

void main() {
  final now = DateTime(2026, 12, 16, 18, 30);

  group('summarizeDay', () {
    test('adds finished sessions and counts a running one until now', () {
      final s = summarizeDay([
        _o(DateTime(2026, 12, 16, 7), end: DateTime(2026, 12, 16, 8)),
        _o(DateTime(2026, 12, 16, 18), sets: 2, volume: 500),
      ], now: now);
      expect(s.sessions, 2);
      expect(s.duration, const Duration(hours: 1, minutes: 30));
      expect(s.workingSets, 5);
      expect(s.volume, 1500);
      expect(s.hasRunningSession, isTrue);
    });

    test('empty day; negative durations are ignored', () {
      expect(summarizeDay(const [], now: now).sessions, 0);
      final s = summarizeDay([
        _o(DateTime(2026, 12, 16, 19), end: DateTime(2026, 12, 16, 18)),
      ], now: now);
      expect(s.duration, Duration.zero);
      expect(s.hasRunningSession, isFalse);
    });
  });

  test('rankMuscleLoad: highest first, ties in enum order, zeros dropped', () {
    final ranking = rankMuscleLoad({
      MuscleId.triceps: 0.5,
      MuscleId.chest: 2,
      MuscleId.frontDelts: 0.5,
      MuscleId.biceps: 0,
    });
    expect(ranking.map((r) => r.muscle), [
      MuscleId.chest,
      MuscleId.frontDelts,
      MuscleId.triceps,
    ]);
    expect(ranking.first.points, 2);
  });
}
