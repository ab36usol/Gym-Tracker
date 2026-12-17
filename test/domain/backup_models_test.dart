import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/backup/backup_models.dart';
import 'package:gym_tracker/domain/exercises/equipment.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';

void main() {
  final sample = BackupData(
    schemaVersion: 2,
    exportedAt: DateTime(2026, 12, 16, 18),
    exercises: const [
      BackupExercise(
        id: 7,
        name: 'Meine Übung',
        equipment: Equipment.cable,
        isCustom: true,
        muscles: {MuscleId.lats: MuscleRole.primary},
      ),
    ],
    plans: [
      BackupPlan(
        name: 'PPL',
        createdAt: DateTime(2026, 12),
        days: const [
          BackupPlanDay(
            id: 3,
            name: 'Push',
            position: 0,
            exercises: [
              BackupPlanExercise(
                exerciseId: 7,
                position: 0,
                targetSets: 3,
                restSeconds: 90,
              ),
            ],
          ),
        ],
      ),
    ],
    sessions: [
      BackupSession(
        date: DateTime(2026, 12, 14),
        startedAt: DateTime(2026, 12, 14, 18),
        planDayId: 3,
        sets: [
          BackupSet(
            exerciseId: 7,
            exercisePosition: 0,
            setNumber: 1,
            reps: 10,
            weight: 62.5,
            completedAt: DateTime(2026, 12, 14, 18, 5),
          ),
        ],
      ),
    ],
    settings: const {'theme_mode': 'dark'},
  );

  Map<String, dynamic> sampleJson() =>
      jsonDecode(encodeBackup(sample)) as Map<String, dynamic>;

  test('encode/decode round trip', () {
    expect(decodeBackup(encodeBackup(sample)), sample);
  });

  test('file starts with format and version, dates are local ISO', () {
    final json = sampleJson();
    expect(json['format'], kBackupFormat);
    expect(json['version'], kBackupFormatVersion);
    expect(json['exportedAt'], '2026-12-16T18:00:00.000');
    expect(((json['exercises'] as List).single as Map)['muscles'], {
      'lats': 'primary',
    });
  });

  void expectRejected(String source, String messagePart) => expect(
    () => decodeBackup(source),
    throwsA(
      isA<BackupFormatException>().having(
        (e) => e.message,
        'message',
        contains(messagePart),
      ),
    ),
  );

  test('rejects files that are not backups', () {
    expectRejected('kein json', 'keine gültige JSON');
    expectRejected('{"format": "other"}', 'keine Sicherung dieser App');
    expectRejected('[1, 2]', 'keine Sicherung dieser App');
  });

  test('rejects backups of newer app versions', () {
    expectRejected(
      jsonEncode(sampleJson()..['version'] = kBackupFormatVersion + 1),
      'neueren App-Version',
    );
  });

  test('rejects damaged backups', () {
    final missingField = sampleJson()..remove('exportedAt');
    expectRejected(jsonEncode(missingField), 'beschädigt');

    final unknownMuscle = sampleJson();
    ((unknownMuscle['exercises'] as List).single as Map)['muscles'] = {
      'tail': 'primary',
    };
    expectRejected(jsonEncode(unknownMuscle), 'beschädigt');

    final danglingExercise = sample.copyWith(exercises: const []);
    expectRejected(encodeBackup(danglingExercise), 'beschädigt');

    final danglingDay = sample.copyWith(plans: const []);
    expectRejected(encodeBackup(danglingDay), 'beschädigt');
  });
}
