import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/muscles/muscle_selection.dart';
import 'package:gym_tracker/widgets/muscle_map/body_geometry.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_colors.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/muscle_map_helpers.dart';
import '../helpers/test_app.dart';

void main() {
  late MuscleMapGeometry geometry;

  setUpAll(() async => geometry = await loadTestGeometry());

  group('muscleIntensityColor', () {
    test('0 = white, 1/3 = light red, 1 = strong red', () {
      expect(muscleIntensityColor(0), kMuscleColorNone);
      expect(muscleIntensityColor(1 / 3), kMuscleColorLight);
      expect(muscleIntensityColor(1), kMuscleColorStrong);
    });

    test('clamps out-of-range values', () {
      expect(muscleIntensityColor(-1), kMuscleColorNone);
      expect(muscleIntensityColor(5), kMuscleColorStrong);
      expect(muscleIntensityColor(double.nan), kMuscleColorNone);
    });

    test('gets redder (less green) with increasing intensity', () {
      var lastGreen = 256.0;
      for (var i = 1; i <= 10; i++) {
        final c = muscleIntensityColor(i / 10);
        expect(c.g * 255, lessThan(lastGreen));
        lastGreen = c.g * 255;
      }
    });
  });

  group('SVG geometry', () {
    test('each view contains exactly the muscles visible from that side', () {
      final front = geometry.front.muscles.keys.toSet();
      final back = geometry.back.muscles.keys.toSet();
      for (final m in MuscleId.values) {
        final onFront = m.side != BodySide.back;
        final onBack = m.side != BodySide.front;
        expect(front.contains(m), onFront, reason: '$m front');
        expect(back.contains(m), onBack, reason: '$m back');
      }
    });

    test('every muscle path lies inside the view box and is not empty', () {
      for (final view in [geometry.front, geometry.back]) {
        for (final MapEntry(key: m, value: path) in view.muscles.entries) {
          final b = path.getBounds();
          expect(b.isEmpty, isFalse, reason: '$m');
          expect(view.viewBox.inflate(1).contains(b.topLeft), isTrue);
          expect(view.viewBox.inflate(1).contains(b.bottomRight), isTrue);
        }
      }
    });

    test('hitTest finds the muscle under a point', () {
      final p = innerPointOf(geometry.front, MuscleId.chest);
      expect(geometry.front.hitTest(p), MuscleId.chest);
      expect(geometry.front.hitTest(const Offset(2, 2)), isNull);
    });

    test('generated SVGs are up to date with the parser (no unknown ids)', () {
      for (final view in BodyView.values) {
        expect(
          () => parseBodySvg(File(view.asset).readAsStringSync()),
          returnsNormally,
        );
      }
      expect(
        () => parseBodySvg(
          '<svg viewBox="0 0 10 10"><path id="wings" d="M0 0L1 1Z"/></svg>',
        ),
        throwsFormatException,
      );
    });

    test('head details tell front and back apart (hair, face, ears)', () {
      for (final view in [geometry.front, geometry.back]) {
        expect(view.shade, isNotNull);
        expect(view.detail, isNotNull);
      }
      // Face lines only on the front, the back of the head is hair.
      final front = geometry.front.detail!.getBounds();
      final back = geometry.back.detail!.getBounds();
      expect(front.top, lessThan(30)); // brows
      expect(back.top, greaterThan(40)); // only the neck groove
      expect(
        geometry.back.shade!.getBounds().bottom,
        greaterThan(geometry.front.shade!.getBounds().bottom + 10),
      );
      // Muscle separations on top (six-pack, calves, …).
      expect(geometry.front.overlay, isNotNull);
      expect(geometry.back.overlay, isNotNull);
      // Optional layers: SVGs without them still parse.
      final plain = parseBodySvg(
        '<svg viewBox="0 0 10 10"><path id="body" d="M0 0L1 1L0 1Z"/></svg>',
      );
      expect(plain.shade, isNull);
      expect(plain.detail, isNull);
      expect(plain.overlay, isNull);
    });
  });

  group('MuscleMap widget', () {
    Future<void> pumpMap(
      WidgetTester tester, {
      required Map<MuscleId, double> intensities,
      ValueChanged<MuscleId>? onTap,
      double width = 400,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            muscleMapGeometryProvider.overrideWith((ref) async => geometry),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: MuscleMap(
                    intensities: intensities,
                    onMuscleTap: onTap,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('paints each muscle with the colour of its intensity', (
      tester,
    ) async {
      await pumpMap(
        tester,
        intensities: roleIntensities({
          MuscleId.chest: MuscleRole.primary,
          MuscleId.triceps: MuscleRole.secondary,
        })..[MuscleId.quads] = 0.5,
      );

      final front = musclePainter(tester, geometry.front);
      final back = musclePainter(tester, geometry.back);
      expect(front.fills[MuscleId.chest], kMuscleColorStrong);
      expect(front.fills[MuscleId.quads], muscleIntensityColor(0.5));
      expect(front.fills[MuscleId.biceps], kMuscleColorNone);
      expect(back.fills[MuscleId.triceps], kMuscleColorLight);
    });

    testWidgets('tapping a muscle reports it and shows its name', (
      tester,
    ) async {
      final tapped = <MuscleId>[];
      await pumpMap(tester, intensities: const {}, onTap: tapped.add);

      await tester.tapAt(
        muscleScreenPoint(tester, geometry.front, MuscleId.chest),
      );
      await tester.pump();
      expect(tapped, [MuscleId.chest]);
      expect(find.text('Brust'), findsOneWidget);

      await tester.tapAt(
        muscleScreenPoint(tester, geometry.back, MuscleId.lats),
      );
      await tester.pump();
      expect(tapped.last, MuscleId.lats);
      expect(find.text('Latissimus'), findsOneWidget);
    });

    testWidgets('narrow width shows one view with a front/back toggle', (
      tester,
    ) async {
      await pumpMap(tester, intensities: const {}, width: 200);

      expect(find.byType(SegmentedButton<BodyView>), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is MuscleMapPainter,
        ),
        findsOneWidget,
      );
      expect(musclePainter(tester, geometry.front), isNotNull);

      await tester.tap(find.text('Hinten'));
      await tester.pumpAndSettle();
      expect(musclePainter(tester, geometry.back), isNotNull);
    });
  });
}
