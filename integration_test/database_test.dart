import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/platform/app_paths.dart';
import 'package:gym_tracker/data/database/connection.dart';
import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:integration_test/integration_test.dart';

class _TempAppPaths implements AppPaths {
  _TempAppPaths(this.dir);

  final Directory dir;

  @override
  Future<Directory> dataDirectory() async => dir;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('file database opens in background isolate and is seeded '
      'from the asset bundle; data survives a restart', (tester) async {
    final dir = await Directory.systemTemp.createTemp('gym_tracker_it_');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // Best effort: Windows may still hold the closed database briefly.
      }
    });

    ProviderContainer open() => ProviderContainer(
      overrides: [appPathsProvider.overrideWithValue(_TempAppPaths(dir))],
    );

    // First start: creates + seeds the database.
    var container = open();
    final exercises = await container.read(exerciseRepositoryProvider).getAll();
    expect(exercises.length, greaterThanOrEqualTo(60));
    final bench = exercises.firstWhere((e) => e.name == 'Bankdrücken');
    expect(bench.primaryMuscles, [MuscleId.chest]);

    final workouts = container.read(workoutRepositoryProvider);
    final session = await workouts.startSession();
    await workouts.addSet(
      sessionId: session,
      exerciseId: bench.id,
      reps: 10,
      weight: 60,
    );
    container.dispose(); // closes the database
    await tester.pump(const Duration(milliseconds: 100));

    expect(File('${dir.path}/$kDatabaseFileName').existsSync(), isTrue);

    // Second start: same file, no duplicate seed, data still there.
    container = open();
    addTearDown(container.dispose);
    final again = await container.read(exerciseRepositoryProvider).getAll();
    expect(again, hasLength(exercises.length));
    final details = await container
        .read(workoutRepositoryProvider)
        .getSessionDetails(session);
    expect(details!.sets.single.weight, 60);
  });
}
