// Renders a comparison sheet of the hand/foot/contour designs
// (kDetailStyles in tool/generate_muscle_svgs.dart), with the active head.
// Run: flutter test tool/body_detail_preview_test.dart
// Output path: env DETAIL_PREVIEW (default build/detail_preview.png).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/widgets/muscle_map/body_geometry.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_colors.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:material_ui/material_ui.dart';

import 'generate_muscle_svgs.dart' as gen;

const _labels = {
  'current': 'Aktuell',
  'd1': 'D1 – Dezent',
  'd2': 'D2 – Mittel',
  'd3': 'D3 – Detailliert',
};

const _notes = {
  'current': 'Ovale Hände, einfache Füße, glatte Muskeln',
  'd1':
      'Neue Hände (Daumen, Finger) und Füße (vorne Zehen, hinten Ferse), '
      'Kniescheibe, Sixpack',
  'd2':
      'D1 + Schlüsselbein, Knöchel, Achillessehne, Ellbogen, '
      'Oberschenkel-, Waden- und Trizeps-Linien',
  'd3':
      'D2 + Handfläche/Knöchel, Bizeps, Unterarm, Sägezahnmuskel, '
      'Gesäß- und Brustlinie',
};

const _intensities = {
  MuscleId.chest: 1.0,
  MuscleId.abs: 2 / 3,
  MuscleId.quads: 1.0,
  MuscleId.biceps: 1 / 3,
  MuscleId.triceps: 2 / 3,
  MuscleId.calves: 1 / 3,
  MuscleId.hamstrings: 2 / 3,
  MuscleId.glutes: 1 / 3,
};

BodyViewGeometry _crop(BodyViewGeometry g, Rect viewBox) => BodyViewGeometry(
  viewBox: viewBox,
  body: g.body,
  muscles: g.muscles,
  shade: g.shade,
  detail: g.detail,
  overlay: g.overlay,
);

Widget _view(BodyViewGeometry g, double width, double height) => ClipRect(
  child: CustomPaint(
    size: Size(width, height),
    painter: MuscleMapPainter(
      geometry: g,
      fills: {
        for (final m in g.muscles.keys)
          m: muscleIntensityColor(_intensities[m] ?? 0),
      },
      bodyColor: const Color(0xFFC4C4C4),
      outlineColor: const Color(0xFF8C8C8C),
      highlightColor: Colors.black,
    ),
  ),
);

class _Sheet extends StatelessWidget {
  const _Sheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget variant(String name) {
      final (frontSvg, backSvg) = gen.buildViews(
        gen.kHeadStyles[gen.kHeadStyle]!,
        gen.kDetailStyles[name]!,
      );
      final front = parseBodySvg(frontSvg);
      final back = parseBodySvg(backSvg);
      Widget cell(Widget child, String caption) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            child,
            Text(caption, style: theme.textTheme.labelMedium),
          ],
        ),
      );
      const h = 300.0;
      return Container(
        width: 1260,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: name == 'current'
              ? Border.all(color: const Color(0xFF9E9E9E), width: 2)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_labels[name]!, style: theme.textTheme.titleLarge),
            Text(_notes[name]!, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                cell(_view(front, 143, h), 'Vorne'),
                cell(_view(back, 143, h), 'Hinten'),
                cell(
                  _view(
                    _crop(front, const Rect.fromLTWH(50, 60, 100, 160)),
                    188,
                    h,
                  ),
                  'Oberkörper vorne',
                ),
                cell(
                  _view(
                    _crop(back, const Rect.fromLTWH(58, 196, 84, 220)),
                    115,
                    h,
                  ),
                  'Beine hinten',
                ),
                cell(
                  _view(
                    _crop(front, const Rect.fromLTWH(60, 280, 80, 135)),
                    178,
                    h,
                  ),
                  'Knie & Füße vorne',
                ),
                cell(
                  _view(
                    _crop(front, const Rect.fromLTWH(20, 200, 28, 52)),
                    140,
                    h * 0.86,
                  ),
                  'Hand vorne',
                ),
                cell(
                  _view(
                    _crop(back, const Rect.fromLTWH(20, 200, 28, 52)),
                    140,
                    h * 0.86,
                  ),
                  'Hand hinten',
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      color: const Color(0xFFFFF8F6),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Muskelkarte – Hände, Füße & Muskeldetails',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          for (final name in _labels.keys) ...[
            variant(name),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

Future<void> _loadFonts() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT'] ?? r'C:\Users\Alexa\flutter'}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> font(String file) async =>
      ByteData.sublistView(await File('$dir/$file').readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final f in ['roboto-regular.ttf', 'roboto-medium.ttf']) {
    if (File('$dir/$f').existsSync()) roboto.addFont(font(f));
  }
  await roboto.load();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('detail preview', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1320, 1700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFFC62828),
          fontFamily: 'Roboto',
        ),
        home: Material(
          child: SingleChildScrollView(
            child: RepaintBoundary(key: key, child: const _Sheet()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(key),
    );
    final out =
        Platform.environment['DETAIL_PREVIEW'] ?? 'build/detail_preview.png';
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.25);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File(out)
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
