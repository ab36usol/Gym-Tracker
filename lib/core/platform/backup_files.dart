import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'backup_files.g.dart';

/// File dialogs for backup export/import.
abstract interface class BackupFiles {
  /// Asks the user where to save [content]. Returns `false` if cancelled.
  Future<bool> save({required String fileName, required String content});

  /// Lets the user pick a backup file. Returns its text, or null if
  /// cancelled.
  Future<String?> pick();
}

/// `file_picker` implementation: native save/open dialogs on Windows, the
/// system document picker (SAF) on Android.
class FilePickerBackupFiles implements BackupFiles {
  const FilePickerBackupFiles();

  @override
  Future<bool> save({required String fileName, required String content}) async {
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Sicherung speichern',
      fileName: fileName,
      bytes: utf8.encode(content),
      mimeType: 'application/json',
      windowsOptions: const WindowsOptions(saveExtensions: ['json']),
    );
    return uri != null;
  }

  @override
  Future<String?> pick() async {
    // FileType.any: Android file managers often don't tag .json files
    // correctly; the content is validated anyway.
    final files = await FilePicker.pickFiles(dialogTitle: 'Sicherung öffnen');
    if (files.isEmpty) return null;
    return utf8.decode(await files.first.readAsBytes(), allowMalformed: true);
  }
}

@Riverpod(keepAlive: true)
BackupFiles backupFiles(Ref ref) => const FilePickerBackupFiles();
