import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/constants/app_info.dart';

void main() {
  test('kAppVersion matches the version in pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([0-9.]+)\+',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(
      kAppVersion,
      version,
      reason:
          'Bump kAppVersion in lib/core/constants/app_info.dart together '
          'with the version in pubspec.yaml.',
    );
  });

  test('release link points to the GitHub releases', () {
    expect(kReleasesUri.scheme, 'https');
    expect(kReleasesUri.host, 'github.com');
    expect(kReleasesUri.path, endsWith('/releases'));
  });
}
