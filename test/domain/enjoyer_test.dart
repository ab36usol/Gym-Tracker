import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/stats/dashboard.dart';
import 'package:gym_tracker/domain/stats/enjoyer.dart';

ExerciseUsage _usage(int id, int sessions, int sets) =>
    ExerciseUsage(exerciseId: id, sessions: sessions, workingSets: sets);

void main() {
  const names = {
    1: 'Bankdrücken',
    2: 'Bizepscurls (Langhantel)',
    3: 'Kniebeuge',
  };

  group('analyzeEnjoyer', () {
    test('no title below the minimum number of trainings', () {
      final result = analyzeEnjoyer(
        sessions: 1,
        muscleSets: const [(MuscleId.biceps, 10)],
        usage: [_usage(2, 1, 10)],
        exerciseNames: names,
      );
      expect(result.hasTitle, isFalse);
      expect(result.missingSessions, kEnjoyerMinSessions - 1);
    });

    test('favourite muscle and exercise', () {
      final result = analyzeEnjoyer(
        sessions: 4,
        muscleSets: const [
          (MuscleId.biceps, 12),
          (MuscleId.chest, 6),
          (MuscleId.forearms, 2),
        ],
        usage: [_usage(1, 2, 6), _usage(2, 4, 12)],
        exerciseNames: names,
      );
      expect(result.missingSessions, 0);
      expect(result.muscle!.title, 'Bizeps Enjoyer');
      expect(result.muscle!.sets, 12);
      expect(result.muscle!.share, closeTo(0.6, 1e-9));
      expect(result.exercise!.title, 'Bizepscurls Enjoyer');
      expect(result.exercise!.exerciseIds, [2]);
      expect(result.exercise!.sessions, 4);
      expect(result.exercise!.workingSets, 12);
    });

    test('exact muscle tie shares the title, at most two', () {
      final result = analyzeEnjoyer(
        sessions: 3,
        muscleSets: const [
          (MuscleId.chest, 8),
          (MuscleId.biceps, 8),
          (MuscleId.quads, 8),
          (MuscleId.calves, 2),
        ],
        usage: const [],
        exerciseNames: names,
      );
      expect(result.muscle!.muscles, [MuscleId.chest, MuscleId.biceps]);
      expect(result.muscle!.title, 'Brust & Bizeps Enjoyer');
      expect(result.exercise, isNull);
    });

    test('tied muscles with the same short name appear once', () {
      final result = analyzeEnjoyer(
        sessions: 3,
        muscleSets: const [(MuscleId.frontDelts, 5), (MuscleId.sideDelts, 5)],
        usage: const [],
        exerciseNames: names,
      );
      expect(result.muscle!.title, 'Schulter Enjoyer');
    });

    test('exercise ranking: sessions first, then sets; exact tie shared', () {
      final bySets = analyzeEnjoyer(
        sessions: 3,
        muscleSets: const [],
        usage: [_usage(1, 3, 9), _usage(3, 3, 12)],
        exerciseNames: names,
      );
      expect(bySets.exercise!.title, 'Kniebeuge Enjoyer');
      expect(bySets.muscle, isNull);

      final tie = analyzeEnjoyer(
        sessions: 3,
        muscleSets: const [],
        usage: [_usage(3, 3, 9), _usage(1, 3, 9), _usage(2, 1, 3)],
        exerciseNames: names,
      );
      expect(tie.exercise!.exerciseIds, [1, 3]);
      expect(tie.exercise!.title, 'Bankdrücken & Kniebeuge Enjoyer');
    });

    test('unknown (deleted) exercises are ignored', () {
      final result = analyzeEnjoyer(
        sessions: 3,
        muscleSets: const [],
        usage: [_usage(99, 5, 20), _usage(1, 2, 6)],
        exerciseNames: names,
      );
      expect(result.exercise!.exerciseIds, [1]);
    });
  });

  group('names', () {
    test('short muscle names for long labels', () {
      expect(enjoyerMuscleName(MuscleId.traps), 'Trapez');
      expect(enjoyerMuscleName(MuscleId.obliques), 'Seitbauch');
      expect(enjoyerMuscleName(MuscleId.glutes), 'Gesäß');
      for (final m in MuscleId.values) {
        expect(enjoyerMuscleName(m).length, lessThanOrEqualTo(16));
      }
    });

    test('exercise qualifier in brackets is removed', () {
      expect(
        enjoyerExerciseName('Rückenstrecker (Hyperextension)'),
        'Rückenstrecker',
      );
      expect(enjoyerExerciseName('Hammercurls'), 'Hammercurls');
      expect(enjoyerExerciseName('(Spezial)'), '(Spezial)');
    });
  });
}
