import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_paths.g.dart';

/// Platform directories used by the app.
abstract interface class AppPaths {
  /// Private, persistent directory for the database and app files.
  /// Windows: %APPDATA%\de.alexander\gym_tracker, Android: app files dir.
  Future<Directory> dataDirectory();
}

class PathProviderAppPaths implements AppPaths {
  const PathProviderAppPaths();

  @override
  Future<Directory> dataDirectory() async {
    final dir = await getApplicationSupportDirectory();
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }
}

@Riverpod(keepAlive: true)
AppPaths appPaths(Ref ref) => const PathProviderAppPaths();
