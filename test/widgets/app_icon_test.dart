import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/widgets/app_icon/app_icon_painter.dart';
import 'package:material_ui/material_ui.dart';

/// Checks that the Android setup matches [AppIconStyle] (aliases, generated
/// resources, Kotlin default). Regenerate icons with
/// `flutter test tool/generate_app_icons_test.dart`.
void main() {
  const res = 'android/app/src/main/res';
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();

  test('every icon style has an alias and generated resources', () {
    for (final style in AppIconStyle.values) {
      final alias =
          '.Icon${style.name[0].toUpperCase()}${style.name.substring(1)}';
      expect(manifest, contains('android:name="$alias"'), reason: alias);
      expect(
        File('$res/mipmap-anydpi-v26/${style.resourceName}.xml').existsSync(),
        isTrue,
        reason: style.name,
      );
      for (final density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
        for (final suffix in ['', '_foreground', '_background']) {
          final file = '$res/mipmap-$density/${style.resourceName}$suffix.png';
          expect(File(file).existsSync(), isTrue, reason: file);
        }
      }
    }
  });

  test('only the default alias is enabled in the manifest', () {
    final enabled = RegExp(
      r'android:name="\.Icon(\w+)"[^>]*android:enabled="true"',
    ).allMatches(manifest).map((m) => m.group(1)!.toLowerCase());
    expect(enabled, [AppIconStyle.defaultStyle.name]);
    final kotlin = File(
      'android/app/src/main/kotlin/de/alexander/gym_tracker/MainActivity.kt',
    ).readAsStringSync();
    expect(
      kotlin,
      contains('DEFAULT_ICON = "${AppIconStyle.defaultStyle.name}"'),
    );
  });

  testWidgets('all designs paint', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Wrap(
          children: [
            for (final style in AppIconStyle.values)
              AppIconPreview(style: style),
          ],
        ),
      ),
    );
    expect(
      find.byType(AppIconPreview),
      findsNWidgets(AppIconStyle.values.length),
    );
  });
}
