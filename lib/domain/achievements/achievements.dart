import 'dart:math' as math;

import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/calculations/records.dart';
import 'package:gym_tracker/domain/calculations/strength.dart';
import 'package:gym_tracker/domain/core/date_utils.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

// Achievements are DERIVED from the training history (no table): the
// history is replayed chronologically, so every tier gets the date it was
// reached – also for trainings logged before this feature existed, and
// after a backup restore.

/// One completed working set (no warm-ups).
class AchievementSet {
  const AchievementSet({
    required this.exerciseId,
    required this.reps,
    required this.weight,
  });

  final int exerciseId;
  final int reps;

  /// kg (0 = bodyweight).
  final double weight;
}

/// A finished training with its working sets (in the order they were done).
class AchievementSession {
  const AchievementSession({
    required this.date,
    required this.startedAt,
    required this.endedAt,
    required this.sets,
    this.planDayId,
  });

  /// Local midnight.
  final DateTime date;
  final DateTime startedAt;
  final DateTime endedAt;
  final int? planDayId;
  final List<AchievementSet> sets;

  Duration get duration => endedAt.difference(startedAt);
}

/// Everything the achievements are computed from.
class AchievementInput {
  const AchievementInput({
    required this.sessions,
    required this.now,
    this.exerciseKeys = const {},
    this.exerciseMuscles = const {},
    this.bodyEntries = const [],
    this.scheduled = const [],
  });

  /// Finished sessions (any order; sorted by start internally).
  final List<AchievementSession> sessions;
  final DateTime now;

  /// Exercise id → seed key (built-ins only).
  final Map<int, String> exerciseKeys;
  final Map<int, Map<MuscleId, MuscleRole>> exerciseMuscles;
  final List<BodyEntry> bodyEntries;

  /// Planned trainings (day + optional plan day).
  final List<({DateTime date, int? planDayId})> scheduled;
}

enum AchievementCategory {
  habit('Dranbleiben'),
  volume('Schwerlast'),
  strength('Kraft & Rekorde'),
  variety('Muskeln & Vielfalt'),
  lifestyle('Gewohnheiten');

  const AchievementCategory(this.label);

  final String label;
}

/// A reached value at a point in time (input of [AchievementStatus]).
typedef AchievementEvent = ({DateTime at, double value});

class AchievementDef {
  const AchievementDef({
    required this.key,
    required this.name,
    required this.category,
    required this.description,
    required this.thresholds,
    required this.tierLabels,
    required this.unit,
    required this.events,
    this.secret = false,
    this.decimals = 0,
  });

  /// Stable id (tests, widget keys, visuals).
  final String key;
  final String name;
  final AchievementCategory category;

  /// What counts (German, shown in the detail sheet).
  final String description;

  /// Increasing; one per tier. A single threshold = one-off badge.
  final List<double> thresholds;

  /// German label per tier, e.g. "10 Trainings".
  final List<String> tierLabels;

  /// Unit of the progress value ("Trainings", "kg", ...).
  final String unit;
  final int decimals;

  /// Hidden ("???") until reached.
  final bool secret;

  /// Values over time; the running maximum decides.
  final List<AchievementEvent> Function(AchievementReplay replay) events;

  int get tierCount => thresholds.length;
}

/// State of one achievement for the user.
class AchievementStatus {
  const AchievementStatus({
    required this.def,
    required this.unlockedAt,
    required this.value,
  });

  final AchievementDef def;

  /// Date each reached tier was unlocked (length = reached tiers).
  final List<DateTime> unlockedAt;

  /// Current (best) value, e.g. 37 trainings.
  final double value;

  int get level => unlockedAt.length;
  bool get isUnlocked => level > 0;
  bool get isComplete => level == def.tierCount;

  /// Shown as "???" (secret and not reached yet).
  bool get isHidden => def.secret && !isUnlocked;

  /// Threshold of the next tier, null when complete.
  double? get nextThreshold => isComplete ? null : def.thresholds[level];

  /// 0..1 towards the next tier (1 when complete).
  double get progressToNext {
    final next = nextThreshold;
    if (next == null) return 1;
    return (value / next).clamp(0.0, 1.0);
  }

  DateTime? get lastUnlockedAt => unlockedAt.lastOrNull;
}

/// Unlocks per tier (for "Neues Abzeichen" after a training).
typedef AchievementUnlock = ({AchievementStatus status, int tier});

/// All tier unlocks that happened exactly at [at] (e.g. the start time of the
/// training just finished), in definition order.
List<AchievementUnlock> unlocksAt(
  Iterable<AchievementStatus> statuses,
  DateTime at,
) => [
  for (final s in statuses)
    for (final (tier, date) in s.unlockedAt.indexed)
      if (date == at) (status: s, tier: tier),
];

/// Reached tiers / all tiers.
({int reached, int total}) achievementTotals(
  Iterable<AchievementStatus> statuses,
) => (
  reached: statuses.fold(0, (n, s) => n + s.level),
  total: statuses.fold(0, (n, s) => n + s.def.tierCount),
);

/// The [limit] most recent unlocks (newest first).
List<AchievementUnlock> latestUnlocks(
  Iterable<AchievementStatus> statuses, {
  int limit = 5,
}) {
  // Only the highest reached tier of each achievement; newest first, ties in
  // definition order.
  final best =
      [
        for (final (i, s) in statuses.indexed)
          if (s.isUnlocked) (index: i, unlock: (status: s, tier: s.level - 1)),
      ]..sort((a, b) {
        final byDate = b.unlock.status.lastUnlockedAt!.compareTo(
          a.unlock.status.lastUnlockedAt!,
        );
        return byDate != 0 ? byDate : a.index.compareTo(b.index);
      });
  return [for (final e in best.take(limit)) e.unlock];
}

List<AchievementStatus> evaluateAchievements(AchievementInput input) {
  final replay = AchievementReplay(input);
  return [for (final def in kAchievements) _status(def, def.events(replay))];
}

AchievementStatus _status(AchievementDef def, List<AchievementEvent> events) {
  final sorted = [...events]..sort((a, b) => a.at.compareTo(b.at));
  final unlocked = <DateTime>[];
  var best = 0.0;
  for (final e in sorted) {
    best = math.max(best, e.value);
    while (unlocked.length < def.thresholds.length &&
        best >= def.thresholds[unlocked.length] - 1e-9) {
      unlocked.add(e.at);
    }
  }
  return AchievementStatus(def: def, unlockedAt: unlocked, value: best);
}

// --- Replay helpers ---------------------------------------------------------

/// Muscle groups for "Allrounder" (primary muscles only).
const Map<String, Set<MuscleId>> kMuscleGroups = {
  'Brust': {MuscleId.chest},
  'Rücken': {MuscleId.lats, MuscleId.traps, MuscleId.lowerBack},
  'Schultern': {MuscleId.frontDelts, MuscleId.sideDelts, MuscleId.rearDelts},
  'Arme': {MuscleId.biceps, MuscleId.triceps, MuscleId.forearms},
  'Beine': {
    MuscleId.quads,
    MuscleId.hamstrings,
    MuscleId.glutes,
    MuscleId.calves,
    MuscleId.adductors,
  },
  'Bauch': {MuscleId.abs, MuscleId.obliques},
};

/// Leg muscles that make a "leg day".
const Set<MuscleId> _legDayMuscles = {
  MuscleId.quads,
  MuscleId.hamstrings,
  MuscleId.glutes,
};

/// Input sorted by time plus small helpers shared by the definitions.
class AchievementReplay {
  AchievementReplay(this.input)
    : sessions = [...input.sessions]
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  final AchievementInput input;
  final List<AchievementSession> sessions;

  /// One event per session with a running count of [counts] sessions.
  List<AchievementEvent> countSessions(
    bool Function(AchievementSession s) counts,
  ) {
    var n = 0;
    return [
      for (final s in sessions)
        if (counts(s)) (at: s.startedAt, value: (++n).toDouble()),
    ];
  }

  /// Running value per session: [add] returns the increment.
  List<AchievementEvent> accumulate(double Function(AchievementSession s) add) {
    var total = 0.0;
    return [
      for (final s in sessions) (at: s.startedAt, value: total += add(s)),
    ];
  }

  /// Longest run of consecutive weeks (Monday based) with a matching session.
  List<AchievementEvent> weekStreaks(bool Function(AchievementSession s) hit) {
    final events = <AchievementEvent>[];
    DateTime? lastWeek;
    var streak = 0;
    for (final s in sessions.where(hit)) {
      final week = startOfWeek(s.date);
      if (week == lastWeek) continue;
      streak = lastWeek != null && daysBetween(lastWeek, week) == 7
          ? streak + 1
          : 1;
      lastWeek = week;
      events.add((at: s.startedAt, value: streak.toDouble()));
    }
    return events;
  }

  /// Running maximum of [value] over the working sets of [seedKey].
  List<AchievementEvent> bestSet(
    double Function(AchievementSet set) value, {
    String? seedKey,
  }) => [
    for (final s in sessions)
      for (final set in s.sets)
        if (seedKey == null || input.exerciseKeys[set.exerciseId] == seedKey)
          (at: s.startedAt, value: value(set)),
  ];

  Iterable<MuscleId> primaryMuscles(int exerciseId) => [
    for (final MapEntry(key: m, value: role)
        in (input.exerciseMuscles[exerciseId] ?? const {}).entries)
      if (role == MuscleRole.primary) m,
  ];

  /// Body weight valid on [day]: last entry on/before it, else the first one.
  double? bodyWeightOn(DateTime day) {
    final weights = bodySeries(input.bodyEntries, BodyMetric.weight);
    if (weights.isEmpty) return null;
    return weights
        .lastWhere((e) => !e.date.isAfter(day), orElse: () => weights.first)
        .value;
  }
}

// --- Definitions ------------------------------------------------------------

List<AchievementEvent> _records(AchievementReplay r) {
  final best = <int, PreviousBest>{};
  var count = 0;
  final events = <AchievementEvent>[];
  for (final s in r.sessions) {
    for (final set in s.sets) {
      final previous = best[set.exerciseId];
      if (newRecords(
        weight: set.weight,
        reps: set.reps,
        previous: previous,
      ).isNotEmpty) {
        events.add((at: s.startedAt, value: (++count).toDouble()));
      }
      best[set.exerciseId] = PreviousBest(
        maxWeight: math.max(previous?.maxWeight ?? 0, set.weight),
        bestOneRepMax: math.max(
          previous?.bestOneRepMax ?? 0,
          estimatedOneRepMax(set.weight, set.reps),
        ),
      );
    }
  }
  return events;
}

List<AchievementEvent> _bigThree(AchievementReplay r) {
  const lifts = ['bench_press', 'squat', 'deadlift'];
  final best = {for (final l in lifts) l: 0.0};
  final events = <AchievementEvent>[];
  for (final s in r.sessions) {
    for (final set in s.sets) {
      final key = r.input.exerciseKeys[set.exerciseId];
      if (key == null || !best.containsKey(key)) continue;
      best[key] = math.max(
        best[key]!,
        estimatedOneRepMax(set.weight, set.reps),
      );
    }
    events.add((at: s.startedAt, value: best.values.fold(0, (a, b) => a + b)));
  }
  return events;
}

/// Bench 1×, squat 1.5×, deadlift 2× body weight: number of goals reached.
List<AchievementEvent> _bodyweightGoals(AchievementReplay r) {
  const goals = {'bench_press': 1.0, 'squat': 1.5, 'deadlift': 2.0};
  final reached = <String>{};
  final events = <AchievementEvent>[];
  for (final s in r.sessions) {
    final bodyWeight = r.bodyWeightOn(s.date);
    if (bodyWeight == null) continue;
    for (final set in s.sets) {
      final key = r.input.exerciseKeys[set.exerciseId];
      final factor = goals[key];
      if (factor != null && set.weight >= factor * bodyWeight - 1e-9) {
        reached.add(key!);
      }
    }
    events.add((at: s.startedAt, value: reached.length.toDouble()));
  }
  return events;
}

List<AchievementEvent> _cartographer(AchievementReplay r) {
  final hit = <MuscleId>{};
  return [
    for (final s in r.sessions)
      (
        at: s.startedAt,
        value:
            (hit..addAll([
                  for (final set in s.sets)
                    ...?r.input.exerciseMuscles[set.exerciseId]?.keys,
                ]))
                .length
                .toDouble(),
      ),
  ];
}

List<AchievementEvent> _allrounder(AchievementReplay r) {
  final groupsPerWeek = <DateTime, Set<String>>{};
  final completeWeeks = <DateTime>{};
  final events = <AchievementEvent>[];
  for (final s in r.sessions) {
    final week = startOfWeek(s.date);
    final groups = groupsPerWeek[week] ??= {};
    for (final set in s.sets) {
      for (final m in r.primaryMuscles(set.exerciseId)) {
        for (final MapEntry(key: name, value: muscles)
            in kMuscleGroups.entries) {
          if (muscles.contains(m)) groups.add(name);
        }
      }
    }
    if (groups.length == kMuscleGroups.length && completeWeeks.add(week)) {
      events.add((at: s.startedAt, value: completeWeeks.length.toDouble()));
    }
  }
  return events;
}

List<AchievementEvent> _explorer(AchievementReplay r) {
  final used = <int>{};
  return [
    for (final s in r.sessions)
      (
        at: s.startedAt,
        value: (used..addAll(s.sets.map((e) => e.exerciseId))).length
            .toDouble(),
      ),
  ];
}

List<AchievementEvent> _enjoyer(AchievementReplay r) {
  final sessionsPerExercise = <int, int>{};
  final events = <AchievementEvent>[];
  for (final s in r.sessions) {
    for (final id in s.sets.map((e) => e.exerciseId).toSet()) {
      final n = sessionsPerExercise[id] = (sessionsPerExercise[id] ?? 0) + 1;
      events.add((at: s.startedAt, value: n.toDouble()));
    }
  }
  return events;
}

List<AchievementEvent> _comeback(AchievementReplay r) => [
  for (var i = 1; i < r.sessions.length; i++)
    if (daysBetween(r.sessions[i - 1].date, r.sessions[i].date) >= 21)
      (at: r.sessions[i].startedAt, value: 1.0),
];

List<AchievementEvent> _anniversary(AchievementReplay r) {
  final first = r.sessions.firstOrNull;
  if (first == null) return const [];
  final day = DateTime(first.date.year + 1, first.date.month, first.date.day);
  return day.isAfter(r.input.now) ? const [] : [(at: day, value: 1.0)];
}

/// Planned trainings that were done (finished session that day, same plan
/// day if linked) – counted at the session's start.
List<AchievementEvent> _planner(AchievementReplay r) {
  final done = <DateTime>[];
  for (final plan in r.input.scheduled) {
    final match = r.sessions.where(
      (s) =>
          isSameDay(s.date, plan.date) &&
          (plan.planDayId == null || s.planDayId == plan.planDayId),
    );
    if (match.isNotEmpty) done.add(match.first.startedAt);
  }
  done.sort();
  return [for (final (i, at) in done.indexed) (at: at, value: i + 1.0)];
}

List<AchievementEvent> _weighIns(AchievementReplay r) {
  final days = bodySeries(
    r.input.bodyEntries,
    BodyMetric.weight,
  ).map((e) => e.date).toSet().toList()..sort();
  return [for (final (i, d) in days.indexed) (at: d, value: i + 1.0)];
}

bool _hasLegs(AchievementReplay r, AchievementSession s) => s.sets.any(
  (set) => r.primaryMuscles(set.exerciseId).any(_legDayMuscles.contains),
);

/// All achievements, in display order.
final List<AchievementDef> kAchievements = [
  // Dranbleiben
  AchievementDef(
    key: 'first_training',
    name: 'Erster Schritt',
    category: AchievementCategory.habit,
    description: 'Schließe dein erstes Training ab.',
    thresholds: const [1],
    tierLabels: const ['1 Training'],
    unit: 'Trainings',
    events: (r) => r.countSessions((_) => true),
  ),
  AchievementDef(
    key: 'trainings',
    name: 'Eisenfresser',
    category: AchievementCategory.habit,
    description: 'Abgeschlossene Trainings.',
    thresholds: const [10, 50, 100, 250],
    tierLabels: const [
      '10 Trainings',
      '50 Trainings',
      '100 Trainings',
      '250 Trainings',
    ],
    unit: 'Trainings',
    events: (r) => r.countSessions((_) => true),
  ),
  AchievementDef(
    key: 'streak',
    name: 'Serientäter',
    category: AchievementCategory.habit,
    description: 'Wochen in Folge mit mindestens einem Training.',
    thresholds: const [4, 12, 26, 52],
    tierLabels: const ['4 Wochen', '12 Wochen', '26 Wochen', '52 Wochen'],
    unit: 'Wochen',
    events: (r) => r.weekStreaks((_) => true),
  ),
  AchievementDef(
    key: 'sets',
    name: 'Satzsammler',
    category: AchievementCategory.habit,
    description: 'Abgehakte Arbeitssätze (ohne Aufwärmsätze).',
    thresholds: const [500, 2000, 5000, 10000],
    tierLabels: const [
      '500 Sätze',
      '2.000 Sätze',
      '5.000 Sätze',
      '10.000 Sätze',
    ],
    unit: 'Sätze',
    events: (r) => r.accumulate((s) => s.sets.length.toDouble()),
  ),
  // Schwerlast
  AchievementDef(
    key: 'volume',
    name: 'Schwerlast',
    category: AchievementCategory.volume,
    description:
        'Insgesamt bewegtes Gewicht (Wiederholungen × Gewicht aller '
        'Arbeitssätze).',
    thresholds: const [10, 150, 400, 2900],
    tierLabels: const [
      '10 t – ein Lastwagen',
      '150 t – ein Blauwal',
      '400 t – ein Jumbojet',
      '2.900 t – eine Mondrakete',
    ],
    unit: 't',
    decimals: 1,
    events: (r) => r.accumulate(
      (s) => s.sets.fold(0.0, (v, set) => v + set.reps * set.weight) / 1000,
    ),
  ),
  // Kraft & Rekorde
  const AchievementDef(
    key: 'records',
    name: 'Rekordjäger',
    category: AchievementCategory.strength,
    description:
        'Sätze mit neuem Rekord (Höchstgewicht oder geschätztes 1RM einer '
        'Übung).',
    thresholds: [5, 25, 100, 250],
    tierLabels: ['5 Rekorde', '25 Rekorde', '100 Rekorde', '250 Rekorde'],
    unit: 'Rekorde',
    events: _records,
  ),
  AchievementDef(
    key: 'bench',
    name: 'Bankdrücker',
    category: AchievementCategory.strength,
    description: 'Ein Arbeitssatz Bankdrücken (Langhantel) mit diesem Gewicht.',
    thresholds: const [50, 75, 100],
    tierLabels: const ['50 kg', '75 kg', '100 kg'],
    unit: 'kg',
    decimals: 1,
    events: (r) => r.bestSet((set) => set.weight, seedKey: 'bench_press'),
  ),
  AchievementDef(
    key: 'club100',
    name: '100-kg-Club',
    category: AchievementCategory.strength,
    description:
        'Ein Arbeitssatz mit mindestens 100 kg – egal bei welcher '
        'Übung.',
    thresholds: const [100],
    tierLabels: const ['100 kg'],
    unit: 'kg',
    decimals: 1,
    events: (r) => r.bestSet((set) => set.weight),
  ),
  const AchievementDef(
    key: 'big_three',
    name: 'Big Three',
    category: AchievementCategory.strength,
    description:
        'Summe deiner besten geschätzten 1RM in Bankdrücken, Kniebeuge und '
        'Kreuzheben.',
    thresholds: [300, 400, 500, 600],
    tierLabels: ['300 kg', '400 kg', '500 kg', '600 kg'],
    unit: 'kg',
    events: _bigThree,
  ),
  const AchievementDef(
    key: 'bodyweight',
    name: 'Eigengewicht bezwungen',
    category: AchievementCategory.strength,
    description:
        'Ziele: Bankdrücken mit 1×, Kniebeuge mit 1,5× und Kreuzheben mit 2× '
        'deinem Körpergewicht (Körpermaße unter Fortschritt, Körper).',
    thresholds: [1, 2, 3],
    tierLabels: ['1 von 3 Zielen', '2 von 3 Zielen', 'Alle 3 Ziele'],
    unit: 'Ziele',
    events: _bodyweightGoals,
  ),
  // Muskeln & Vielfalt
  AchievementDef(
    key: 'cartographer',
    name: 'Kartograf',
    category: AchievementCategory.variety,
    description: 'Trainiere jeden Muskel der Muskelkarte mindestens einmal.',
    thresholds: [MuscleId.values.length.toDouble()],
    tierLabels: ['Alle ${MuscleId.values.length} Muskeln'],
    unit: 'Muskeln',
    events: _cartographer,
  ),
  const AchievementDef(
    key: 'allrounder',
    name: 'Allrounder',
    category: AchievementCategory.variety,
    description:
        'Wochen, in denen du Brust, Rücken, Schultern, Arme, Beine und Bauch '
        'trainiert hast.',
    thresholds: [1, 5, 20],
    tierLabels: ['1 Woche', '5 Wochen', '20 Wochen'],
    unit: 'Wochen',
    events: _allrounder,
  ),
  const AchievementDef(
    key: 'explorer',
    name: 'Entdecker',
    category: AchievementCategory.variety,
    description: 'Verschiedene Übungen, die du trainiert hast.',
    thresholds: [10, 25, 50],
    tierLabels: ['10 Übungen', '25 Übungen', '50 Übungen'],
    unit: 'Übungen',
    events: _explorer,
  ),
  AchievementDef(
    key: 'leg_day',
    name: 'Beintag-Held',
    category: AchievementCategory.variety,
    description: 'Never skip leg day: Wochen in Folge mit Beintraining.',
    thresholds: const [4, 12, 26],
    tierLabels: const ['4 Wochen', '12 Wochen', '26 Wochen'],
    unit: 'Wochen',
    events: (r) => r.weekStreaks((s) => _hasLegs(r, s)),
  ),
  const AchievementDef(
    key: 'enjoyer',
    name: 'Echter Enjoyer',
    category: AchievementCategory.variety,
    description: 'So viele Trainings mit derselben Übung.',
    thresholds: [25, 50, 100],
    tierLabels: ['25 Trainings', '50 Trainings', '100 Trainings'],
    unit: 'Trainings',
    events: _enjoyer,
  ),
  // Gewohnheiten
  AchievementDef(
    key: 'early_bird',
    name: 'Frühaufsteher',
    category: AchievementCategory.lifestyle,
    description: 'Trainings, die vor 10 Uhr begonnen haben.',
    thresholds: const [10],
    tierLabels: const ['10 Trainings'],
    unit: 'Trainings',
    events: (r) => r.countSessions((s) => s.startedAt.hour < 10),
  ),
  AchievementDef(
    key: 'night_owl',
    name: 'Nachteule',
    category: AchievementCategory.lifestyle,
    description: 'Trainings, die ab 19 Uhr begonnen haben.',
    thresholds: const [10],
    tierLabels: const ['10 Trainings'],
    unit: 'Trainings',
    secret: true,
    events: (r) => r.countSessions((s) => s.startedAt.hour >= 19),
  ),
  AchievementDef(
    key: 'weekend',
    name: 'Wochenendkrieger',
    category: AchievementCategory.lifestyle,
    description: 'Trainings am Samstag oder Sonntag.',
    thresholds: const [20],
    tierLabels: const ['20 Trainings'],
    unit: 'Trainings',
    events: (r) => r.countSessions(
      (s) =>
          s.date.weekday == DateTime.saturday ||
          s.date.weekday == DateTime.sunday,
    ),
  ),
  AchievementDef(
    key: 'express',
    name: 'Express',
    category: AchievementCategory.lifestyle,
    description: 'Ein Training unter 30 Minuten mit mindestens 12 Sätzen.',
    thresholds: const [1],
    tierLabels: const ['Geschafft'],
    unit: '',
    events: (r) => r.countSessions(
      (s) => s.duration < const Duration(minutes: 30) && s.sets.length >= 12,
    ),
  ),
  AchievementDef(
    key: 'marathon',
    name: 'Marathon',
    category: AchievementCategory.lifestyle,
    description: 'Ein Training, das länger als 2 Stunden gedauert hat.',
    thresholds: const [1],
    tierLabels: const ['Geschafft'],
    unit: '',
    secret: true,
    events: (r) =>
        r.countSessions((s) => s.duration > const Duration(hours: 2)),
  ),
  const AchievementDef(
    key: 'comeback',
    name: 'Comeback',
    category: AchievementCategory.lifestyle,
    description: 'Nach mindestens 3 Wochen Pause wieder trainiert.',
    thresholds: [1],
    tierLabels: ['Geschafft'],
    unit: '',
    secret: true,
    events: _comeback,
  ),
  AchievementDef(
    key: 'new_year',
    name: 'Silvester-Pump',
    category: AchievementCategory.lifestyle,
    description: 'Ein Training am 31. Dezember oder 1. Januar.',
    thresholds: const [1],
    tierLabels: const ['Geschafft'],
    unit: '',
    secret: true,
    events: (r) => r.countSessions(
      (s) =>
          (s.date.month == 12 && s.date.day == 31) ||
          (s.date.month == 1 && s.date.day == 1),
    ),
  ),
  const AchievementDef(
    key: 'anniversary',
    name: 'Jahrestag',
    category: AchievementCategory.lifestyle,
    description: 'Ein Jahr seit deinem ersten Training.',
    thresholds: [1],
    tierLabels: ['1 Jahr'],
    unit: '',
    events: _anniversary,
  ),
  const AchievementDef(
    key: 'planner',
    name: 'Planer',
    category: AchievementCategory.lifestyle,
    description: 'Im Kalender geplante Trainings, die du auch gemacht hast.',
    thresholds: [10],
    tierLabels: ['10 Trainings'],
    unit: 'Trainings',
    events: _planner,
  ),
  const AchievementDef(
    key: 'weigh_ins',
    name: 'Am Ball',
    category: AchievementCategory.lifestyle,
    description: 'Tage, an denen du dein Körpergewicht eingetragen hast.',
    thresholds: [10, 30, 100],
    tierLabels: ['10 Tage', '30 Tage', '100 Tage'],
    unit: 'Tage',
    events: _weighIns,
  ),
];
