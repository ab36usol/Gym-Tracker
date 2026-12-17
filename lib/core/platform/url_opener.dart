import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

part 'url_opener.g.dart';

/// Opens web links outside the app (browser / YouTube app).
abstract interface class UrlOpener {
  /// Returns `false` if no app could open [uri].
  Future<bool> open(Uri uri);
}

/// `url_launcher` implementation (works on Windows and Android).
class LauncherUrlOpener implements UrlOpener {
  const LauncherUrlOpener();

  @override
  Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      return false;
    }
  }
}

@Riverpod(keepAlive: true)
UrlOpener urlOpener(Ref ref) => const LauncherUrlOpener();
