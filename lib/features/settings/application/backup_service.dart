import 'dart:io';

import 'package:gym_tracker/core/platform/app_paths.dart';
import 'package:gym_tracker/core/platform/backup_files.dart';
import 'package:gym_tracker/core/utils/clock.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/data/repositories/backup_repository.dart';
import 'package:gym_tracker/data/repositories/workout_repository.dart';
import 'package:gym_tracker/domain/backup/backup_models.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'backup_service.g.dart';

/// Automatic copies made before an import (oldest are deleted).
const int kSafetyBackupsToKeep = 5;

/// Export/import workflow: file dialogs, validation and the automatic
/// safety copy before an import.
class BackupService {
  BackupService({
    required this._repository,
    required this._workouts,
    required this._files,
    required this._paths,
    required this._clock,
  });

  final BackupRepository _repository;
  final WorkoutRepository _workouts;
  final BackupFiles _files;
  final AppPaths _paths;
  final Clock _clock;

  static String fileNameFor(DateTime now) =>
      'gym-tracker-sicherung-${DateFormat('yyyy-MM-dd').format(now)}.json';

  /// Asks for a location and writes the backup. `false` = cancelled.
  Future<bool> exportToFile() async {
    final now = _clock.now();
    final data = await _repository.exportAll(now: now);
    return _files.save(fileName: fileNameFor(now), content: encodeBackup(data));
  }

  /// Lets the user pick a backup and validates it (null = cancelled).
  /// Throws [BackupFormatException] for invalid files.
  Future<BackupData?> pickBackup() async {
    final content = await _files.pick();
    return content == null ? null : decodeBackup(content);
  }

  /// Whether a workout is running (import is blocked then).
  Future<bool> hasRunningWorkout() async =>
      await _workouts.findRunningSession() != null;

  /// Saves a safety copy of the current data, then replaces everything with
  /// [data]. Returns the safety copy.
  Future<File> importBackup(BackupData data) async {
    final safety = await _writeSafetyCopy();
    await _repository.importAll(data);
    return safety;
  }

  Future<File> _writeSafetyCopy() async {
    final now = _clock.now();
    final dir = Directory(
      p.join((await _paths.dataDirectory()).path, 'backups'),
    );
    await dir.create(recursive: true);
    final stamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(now);
    final file = File(p.join(dir.path, 'vor-import_$stamp.json'));
    await file.writeAsString(
      encodeBackup(await _repository.exportAll(now: now)),
      flush: true,
    );

    // Keep only the newest copies (names sort chronologically).
    final copies =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => p.basename(f.path).startsWith('vor-import_'))
            .toList()
          ..sort((a, b) => b.path.compareTo(a.path));
    for (final old in copies.skip(kSafetyBackupsToKeep)) {
      await old.delete();
    }
    return file;
  }
}

@riverpod
BackupService backupService(Ref ref) => BackupService(
  repository: ref.watch(backupRepositoryProvider),
  workouts: ref.watch(workoutRepositoryProvider),
  files: ref.watch(backupFilesProvider),
  paths: ref.watch(appPathsProvider),
  clock: ref.watch(clockProvider),
);
