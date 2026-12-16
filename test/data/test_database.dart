import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:gym_tracker/data/database/app_database.dart';
import 'package:gym_tracker/data/seed/seed_exercises.dart';

/// Fresh in-memory database, seeded from the real asset file.
AppDatabase createTestDatabase({bool seed = true}) {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(
    NativeDatabase.memory(),
    seedLoader: seed ? () => File(kExerciseSeedAsset).readAsString() : null,
  );
}

/// Id of a seeded exercise by its seed key.
Future<int> seededExerciseId(AppDatabase db, String key) async {
  final row = await (db.select(
    db.exercises,
  )..where((e) => e.seedKey.equals(key))).getSingle();
  return row.id;
}
