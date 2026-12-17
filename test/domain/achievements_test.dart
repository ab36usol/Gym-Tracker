import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/achievements/achievements.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

const bench = 1;
const squat = 2;
const deadlift = 3;
const curl = 4;

const keys = {bench: 'bench_press', squat: 'squat', deadlift: 'deadlift'};
const muscles = {
  bench: {
    MuscleId.chest: MuscleRole.primary,
    MuscleId.triceps: MuscleRole.secondary,
  },
  squat: {
    MuscleId.quads: MuscleRole.primary,
    MuscleId.glutes: MuscleRole.primary,
  },
  deadlift: {
    MuscleId.hamstrings: MuscleRole.primary,
    MuscleId.lowerBack: MuscleRole.primary,
  },
  curl: {MuscleId.biceps: MuscleRole.primary},
};

AchievementSession session(
  DateTime start, {
  List<AchievementSet> sets = const [],
  Duration duration = const Duration(hours: 1),
  int? planDayId,
}) => AchievementSession(
  date: DateTime(start.year, start.month, start.day),
  startedAt: start,
  endedAt: start.add(duration),
  planDayId: planDayId,
  sets: sets,
);

AchievementSet set(int exercise, int reps, double weight) =>
    AchievementSet(exerciseId: exercise, reps: reps, weight: weight);

AchievementStatus statusOf(
  String key,
  List<AchievementSession> sessions, {
  DateTime? now,
  List<BodyEntry> body = const [],
  List<({DateTime date, int? planDayId})> scheduled = const [],
}) => evaluateAchievements(
  AchievementInput(
    sessions: sessions,
    now: now ?? DateTime(2026, 12, 16),
    exerciseKeys: keys,
    exerciseMuscles: muscles,
    bodyEntries: body,
    scheduled: scheduled,
  ),
).singleWhere((s) => s.def.key == key);

/// [count] trainings, one per day from 1.1.2026, 18:00.
List<AchievementSession> daily(int count, {List<AchievementSet>? sets}) => [
  for (var i = 0; i < count; i++)
    session(DateTime(2026, 1, 1 + i, 18), sets: sets ?? [set(curl, 10, 20)]),
];

void main() {
  test('definitions: unique keys, increasing thresholds, labels per tier', () {
    expect(
      kAchievements.map((a) => a.key).toSet(),
      hasLength(kAchievements.length),
    );
    for (final a in kAchievements) {
      expect(a.tierLabels, hasLength(a.thresholds.length), reason: a.key);
      for (var i = 1; i < a.thresholds.length; i++) {
        expect(
          a.thresholds[i],
          greaterThan(a.thresholds[i - 1]),
          reason: a.key,
        );
      }
      expect(a.thresholds.length, inInclusiveRange(1, 4), reason: a.key);
    }
  });

  test('no history: nothing unlocked, totals count all tiers', () {
    final statuses = evaluateAchievements(
      AchievementInput(sessions: const [], now: DateTime(2026, 12, 16)),
    );
    expect(statuses.every((s) => !s.isUnlocked), isTrue);
    final totals = achievementTotals(statuses);
    expect(totals.reached, 0);
    expect(totals.total, kAchievements.fold(0, (n, a) => n + a.tierCount));
    // Secret ones stay hidden.
    expect(
      statuses.where((s) => s.isHidden).map((s) => s.def.key),
      containsAll(['night_owl', 'marathon', 'comeback', 'new_year']),
    );
  });

  test('trainings: tiers get the date of the training that reached them', () {
    final s = statusOf('trainings', daily(12));
    expect(s.level, 1);
    expect(s.unlockedAt, [DateTime(2026, 1, 10, 18)]);
    expect(s.value, 12);
    expect(s.nextThreshold, 50);
    expect(s.progressToNext, closeTo(12 / 50, 1e-9));
    expect(statusOf('first_training', daily(1)).isComplete, isTrue);
  });

  test('week streak: longest run counts, gaps restart it', () {
    final sessions = [
      for (final d in [5, 12, 19, 26]) session(DateTime(2026, 1, d, 18)),
      session(DateTime(2026, 3, 2, 18)), // gap → restart
      session(DateTime(2026, 3, 3, 18)), // same week
    ];
    final s = statusOf('streak', sessions);
    expect(s.value, 4);
    expect(s.unlockedAt, [DateTime(2026, 1, 26, 18)]);
  });

  test('volume in tonnes, bench by weight, 100-kg club for any lift', () {
    final sessions = [
      session(
        DateTime(2026, 1, 1, 18),
        sets: [set(bench, 10, 60), set(squat, 5, 100)],
      ),
      session(DateTime(2026, 1, 8, 18), sets: [set(bench, 5, 77.5)]),
    ];
    // 600 + 500 + 387,5 kg
    expect(statusOf('volume', sessions).value, closeTo(1.4875, 1e-9));
    final benchStatus = statusOf('bench', sessions);
    expect(benchStatus.level, 2);
    expect(benchStatus.unlockedAt, [
      DateTime(2026, 1, 1, 18),
      DateTime(2026, 1, 8, 18),
    ]);
    expect(statusOf('club100', sessions).isComplete, isTrue);
  });

  test('records: first set never counts, each record set counts once', () {
    final sessions = [
      session(DateTime(2026, 1, 1, 18), sets: [set(bench, 8, 60)]),
      session(
        DateTime(2026, 1, 3, 18),
        // weight + 1RM record in one set = 1; equal set = 0; more reps = 1
        sets: [set(bench, 8, 62.5), set(bench, 8, 62.5), set(bench, 10, 62.5)],
      ),
    ];
    expect(statusOf('records', sessions).value, 2);
  });

  test('big three sums the best estimated 1RMs', () {
    final s = statusOf('big_three', [
      session(
        DateTime(2026, 1, 1, 18),
        sets: [set(bench, 1, 100), set(squat, 1, 130)],
      ),
      session(DateTime(2026, 1, 3, 18), sets: [set(deadlift, 1, 170)]),
    ]);
    expect(s.value, 400);
    expect(s.level, 2);
    expect(s.unlockedAt.last, DateTime(2026, 1, 3, 18));
  });

  test('body-weight goals use the weight valid on that day', () {
    final body = [
      BodyEntry(
        date: DateTime(2026, 1, 1),
        metric: BodyMetric.weight,
        value: 80,
      ),
      BodyEntry(
        date: DateTime(2026, 2, 1),
        metric: BodyMetric.weight,
        value: 90,
      ),
    ];
    final sessions = [
      session(DateTime(2026, 1, 10, 18), sets: [set(bench, 3, 80)]), // 1× ✓
      session(DateTime(2026, 2, 10, 18), sets: [set(squat, 3, 125)]), // < 135
      session(DateTime(2026, 2, 12, 18), sets: [set(deadlift, 3, 180)]), // 2× ✓
    ];
    final s = statusOf('bodyweight', sessions, body: body);
    expect(s.value, 2);
    expect(s.unlockedAt, [
      DateTime(2026, 1, 10, 18),
      DateTime(2026, 2, 12, 18),
    ]);
    // No body weight: nothing counts.
    expect(statusOf('bodyweight', sessions).value, 0);
  });

  test('cartographer, allrounder, explorer, leg day', () {
    final week = [
      session(
        DateTime(2026, 1, 5, 18),
        sets: [set(bench, 8, 60), set(squat, 8, 80)],
      ),
      session(
        DateTime(2026, 1, 7, 18),
        sets: [set(deadlift, 5, 100), set(curl, 10, 15)],
      ),
    ];
    // chest, triceps, quads, glutes, hamstrings, lower back, biceps
    expect(statusOf('cartographer', week).value, 7);
    // No shoulders and abs → not all groups.
    expect(statusOf('allrounder', week).value, 0);
    expect(statusOf('explorer', week).value, 4);
    expect(statusOf('leg_day', week).value, 1);
  });

  test('habits: early bird before 10, night owl from 19, weekend, express', () {
    final sessions = [
      session(DateTime(2026, 1, 3, 9, 59)), // Saturday, early
      session(DateTime(2026, 1, 4, 19)), // Sunday, night owl
      session(DateTime(2026, 1, 5, 10)), // Monday, neither
      session(
        DateTime(2026, 1, 6, 12),
        duration: const Duration(minutes: 29),
        sets: List.filled(12, set(curl, 10, 15)),
      ),
    ];
    expect(statusOf('early_bird', sessions).value, 1);
    expect(statusOf('night_owl', sessions).value, 1);
    expect(statusOf('weekend', sessions).value, 2);
    expect(statusOf('express', sessions).isUnlocked, isTrue);
    expect(statusOf('marathon', sessions).isUnlocked, isFalse);
  });

  test('comeback, new year and anniversary', () {
    final sessions = [
      session(DateTime(2025, 12, 31, 11)),
      session(DateTime(2026, 1, 21, 18)), // 21 days later
    ];
    expect(statusOf('comeback', sessions).unlockedAt, [
      DateTime(2026, 1, 21, 18),
    ]);
    expect(statusOf('new_year', sessions).isUnlocked, isTrue);
    final anniversary = statusOf(
      'anniversary',
      sessions,
      now: DateTime(2026, 12, 31),
    );
    expect(anniversary.unlockedAt, [DateTime(2026, 12, 31)]);
    expect(
      statusOf('anniversary', sessions, now: DateTime(2026, 12, 30)).isUnlocked,
      isFalse,
    );
  });

  test('planner counts planned days with a matching training', () {
    final sessions = [
      session(DateTime(2026, 1, 5, 18), planDayId: 7),
      session(DateTime(2026, 1, 7, 18)),
    ];
    final s = statusOf(
      'planner',
      sessions,
      scheduled: [
        (date: DateTime(2026, 1, 5), planDayId: 7), // done
        (date: DateTime(2026, 1, 7), planDayId: 8), // other plan day
        (date: DateTime(2026, 1, 7), planDayId: null), // any training
        (date: DateTime(2026, 1, 9), planDayId: null), // missed
      ],
    );
    expect(s.value, 2);
  });

  test('weigh-ins count days with a body weight', () {
    final body = [
      for (var i = 0; i < 10; i++)
        BodyEntry(
          date: DateTime(2026, 1, 1 + i),
          metric: BodyMetric.weight,
          value: 80,
        ),
      BodyEntry(
        date: DateTime(2026, 1, 3),
        metric: BodyMetric.waist,
        value: 85,
      ),
    ];
    final s = statusOf('weigh_ins', const [], body: body);
    expect(s.unlockedAt, [DateTime(2026, 1, 10)]);
  });

  test('unlocksAt and latestUnlocks', () {
    final statuses = evaluateAchievements(
      AchievementInput(sessions: daily(10), now: DateTime(2026, 12, 16)),
    );
    final last = DateTime(2026, 1, 10, 18);
    expect(unlocksAt(statuses, last).map((u) => (u.status.def.key, u.tier)), [
      ('trainings', 0),
    ]);
    final latest = latestUnlocks(statuses);
    // Started on 1 January: Silvester-Pump as well.
    expect(latest.map((u) => u.status.def.key), [
      'trainings',
      'first_training',
      'new_year',
    ]);
  });
}
