import 'dart:math' as math;

import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/muscles/muscle_groups.dart';

// Recovery estimate ("Erholung"): every exercise of a session leaves some
// fatigue in its muscles that fades linearly until the muscle is recovered
// (large muscles ~72 h, small ones ~48 h). A rough guide, not physiology.

/// Working sets of one exercise in one session.
class ExerciseLoad {
  const ExerciseLoad({
    required this.exerciseId,
    required this.at,
    required this.sets,
  });

  final int exerciseId;

  /// When the last of these sets was completed.
  final DateTime at;

  /// One-sided sets count half.
  final num sets;
}

/// Recovery time of large muscles (chest, back, legs).
const int kRecoveryLargeMuscleHours = 72;

/// Recovery time of small muscles (shoulders, arms, abs, calves, …).
const int kRecoverySmallMuscleHours = 48;

/// How far back the history matters (= longest recovery time).
const Duration kRecoveryWindow = Duration(hours: kRecoveryLargeMuscleHours);

/// Effective sets (primary 1, secondary 0.5) of one exercise that fully
/// tire a muscle.
const double kRecoveryFullLoadSets = 6;

/// Below this fatigue a muscle counts as recovered ("bereit").
const double kRecoveryReadyBelow = 0.25;

/// Above this fatigue a muscle counts as tired ("ermüdet").
const double kRecoveryTiredFrom = 0.6;

const Set<MuscleId> kLargeMuscles = {
  MuscleId.chest,
  MuscleId.lats,
  MuscleId.traps,
  MuscleId.lowerBack,
  MuscleId.glutes,
  MuscleId.quads,
  MuscleId.hamstrings,
};

int recoveryHoursOf(MuscleId muscle) => kLargeMuscles.contains(muscle)
    ? kRecoveryLargeMuscleHours
    : kRecoverySmallMuscleHours;

enum RecoveryState {
  recovered('erholt'),
  recovering('erholt sich'),
  tired('ermüdet');

  const RecoveryState(this.label);

  final String label;
}

RecoveryState recoveryStateOf(double fatigue) => fatigue >= kRecoveryTiredFrom
    ? RecoveryState.tired
    : fatigue >= kRecoveryReadyBelow
    ? RecoveryState.recovering
    : RecoveryState.recovered;

/// Fatigue of one muscle (0 = fresh … 1 = fully tired) and when it is
/// ready again (null = already ready).
class MuscleRecovery {
  const MuscleRecovery({
    required this.muscle,
    required this.fatigue,
    this.readyAt,
  });

  final MuscleId muscle;
  final double fatigue;
  final DateTime? readyAt;

  RecoveryState get state => recoveryStateOf(fatigue);
}

/// One fading fatigue contribution.
typedef _Contribution = ({DateTime at, double initial, int hours});

double _fatigueAt(List<_Contribution> parts, DateTime time) {
  var sum = 0.0;
  for (final p in parts) {
    final elapsed = math.max(0, time.difference(p.at).inMinutes) / 60;
    final left = 1 - elapsed / p.hours;
    if (left > 0) sum += p.initial * left;
  }
  return math.min(sum, 1);
}

/// Fatigue of every muscle with load in the last [kRecoveryWindow]
/// (others are fully recovered and omitted), most tired first.
List<MuscleRecovery> muscleRecovery(
  Iterable<ExerciseLoad> loads,
  Map<int, Map<MuscleId, MuscleRole>> musclesByExercise, {
  required DateTime now,
}) {
  final parts = <MuscleId, List<_Contribution>>{};
  for (final load in loads) {
    // Loads slightly after [now] (rounded clock) count as "just now".
    if (load.sets <= 0) continue;
    final muscles = musclesByExercise[load.exerciseId] ?? const {};
    for (final MapEntry(key: muscle, value: role) in muscles.entries) {
      final share = role == MuscleRole.primary ? 1.0 : 0.5;
      (parts[muscle] ??= []).add((
        at: load.at,
        initial: math.min(load.sets * share / kRecoveryFullLoadSets, 1),
        hours: recoveryHoursOf(muscle),
      ));
    }
  }
  final result = <MuscleRecovery>[];
  for (final MapEntry(key: muscle, value: list) in parts.entries) {
    final fatigue = _fatigueAt(list, now);
    if (fatigue <= 0) continue;
    DateTime? readyAt;
    if (fatigue >= kRecoveryReadyBelow) {
      // Piecewise linear and falling: step in 15-minute increments.
      var t = now;
      final end = now.add(Duration(hours: recoveryHoursOf(muscle)));
      while (t.isBefore(end) && _fatigueAt(list, t) >= kRecoveryReadyBelow) {
        t = t.add(const Duration(minutes: 15));
      }
      readyAt = t;
    }
    result.add(
      MuscleRecovery(muscle: muscle, fatigue: fatigue, readyAt: readyAt),
    );
  }
  result.sort((a, b) {
    final byFatigue = b.fatigue.compareTo(a.fatigue);
    return byFatigue != 0
        ? byFatigue
        : a.muscle.index.compareTo(b.muscle.index);
  });
  return result;
}

/// Recovery of a muscle group = its most tired muscle.
class GroupRecovery {
  const GroupRecovery({
    required this.group,
    required this.fatigue,
    this.readyAt,
  });

  final String group;
  final double fatigue;
  final DateTime? readyAt;

  RecoveryState get state => recoveryStateOf(fatigue);
}

/// All [kMuscleGroups] in their fixed order.
List<GroupRecovery> groupRecovery(List<MuscleRecovery> muscles) {
  final byMuscle = {for (final m in muscles) m.muscle: m};
  return [
    for (final MapEntry(key: group, value: members) in kMuscleGroups.entries)
      () {
        var fatigue = 0.0;
        DateTime? readyAt;
        for (final m in members) {
          final r = byMuscle[m];
          if (r == null) continue;
          fatigue = math.max(fatigue, r.fatigue);
          final at = r.readyAt;
          if (at != null && (readyAt == null || at.isAfter(readyAt))) {
            readyAt = at;
          }
        }
        return GroupRecovery(group: group, fatigue: fatigue, readyAt: readyAt);
      }(),
  ];
}
