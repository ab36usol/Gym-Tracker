/// App version shown in the settings. MUST match `version:` in
/// `pubspec.yaml` (without the build number): a test checks this, and the
/// release workflow runs the tests, so a forgotten bump blocks the release.
const String kAppVersion = '1.0.0';

/// Release page on GitHub (new versions, also used by Obtainium).
final Uri kReleasesUri = Uri.parse(
  'https://github.com/ab36usol/Gym-Tracker/releases',
);
