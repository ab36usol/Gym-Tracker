import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:gym_tracker/core/platform/app_paths.dart';
import 'package:path/path.dart' as p;

const String kDatabaseFileName = 'gym_tracker.sqlite';

/// Opens the SQLite file lazily in a background isolate so queries never
/// block the UI thread.
QueryExecutor openAppDatabaseConnection(AppPaths paths) {
  return LazyDatabase(() async {
    final dir = await paths.dataDirectory();
    final file = File(p.join(dir.path, kDatabaseFileName));
    return NativeDatabase.createInBackground(file);
  });
}
