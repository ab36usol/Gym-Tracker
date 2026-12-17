// Renders a comparison sheet of the muscle-map head/neck designs
// (kHeadStyles in tool/generate_muscle_svgs.dart): full body + zoomed head,
// front and back, for every variant.
// Run: flutter test tool/head_preview_test.dart
// Output path: env HEAD_PREVIEW (default build/head_preview.png).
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
  'a': 'A – ohne Augen (Referenz)',
  'a1': 'A1 – Augen als Punkte',
  'a2': 'A2 – Augen als Lid-Linien',
  'a3': 'A3 – Punkte + Augenbrauen',
};

const _notes = {
  'a': 'Wie im letzten Vergleich ausgewählt',
  'a1': 'Kleine dunkle Punkte',
  'a2': 'Schmale Bögen (wirkt ruhiger, „geschlossen“)',
  'a3': 'Punkte und angedeutete Brauen',
};

const _intensities = {
  MuscleId.chest: 1.0,
  MuscleId.frontDelts: 1 / 3,
  MuscleId.triceps: 1 / 3,
  MuscleId.traps: 2 / 3,
  MuscleId.lats: 1.0,
  MuscleId.biceps: 2 / 3,
};

BodyViewGeometry _crop(BodyViewGeometry g, Rect viewBox) => BodyViewGeometry(
  viewBox: viewBox,
  body: g.body,
  muscles: g.muscles,
  shade: g.shade,
  detail: g.detail,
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
    const head = Rect.fromLTWH(66, 2, 68, 76);
    Widget variant(String name) {
      final style = gen.kHeadStyles[name]!;
      final front = parseBodySvg(
        gen.buildSvg(
          'front',
          gen.frontMuscles,
          head: style.front,
          shade: style.frontShade,
          detail: style.frontDetail,
        ),
      );
      final back = parseBodySvg(
        gen.buildSvg(
          'back',
          gen.backMuscles,
          head: style.back,
          shade: style.backShade,
          detail: style.backDetail,
        ),
      );
      Widget caption(String text) =>
          Text(text, style: theme.textTheme.labelMedium);
      return Container(
        width: 560,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: name == 'a'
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
                Column(children: [_view(front, 110, 231), caption('Vorne')]),
                Column(children: [_view(back, 110, 231), caption('Hinten')]),
                const SizedBox(width: 8),
                Column(
                  children: [
                    _view(_crop(front, head), 150, 168),
                    caption('Kopf vorne'),
                  ],
                ),
                Column(
                  children: [
                    _view(_crop(back, head), 150, 168),
                    caption('Kopf hinten'),
                  ],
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
            'Muskelkarte – Variante A mit Augen',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [for (final name in _labels.keys) variant(name)],
          ),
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

  testWidgets('head preview', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1200, 900);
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
        Platform.environment['HEAD_PREVIEW'] ?? 'build/head_preview.png';
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File(out)
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
