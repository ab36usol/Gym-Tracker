import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/widgets/muscle_map/body_geometry.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_map.dart';
import 'package:material_ui/material_ui.dart';

/// A point (in SVG units) inside [muscle] that is not covered by another
/// muscle drawn on top of it.
Offset innerPointOf(BodyViewGeometry view, MuscleId muscle) {
  final path = view.muscles[muscle]!;
  final b = path.getBounds();
  for (var dy = 0.0; dy < b.height / 2; dy += 1) {
    for (var x = b.left + 1; x < b.right; x += 1) {
      for (final y in [b.center.dy + dy, b.center.dy - dy]) {
        final p = Offset(x + 3, y);
        if (path.contains(p) && view.hitTest(p) == muscle) return p;
      }
    }
  }
  throw StateError('no inner point for $muscle');
}

Finder findMusclePainter(BodyViewGeometry view) => find.byWidgetPredicate(
  (w) =>
      w is CustomPaint &&
      w.painter is MuscleMapPainter &&
      (w.painter! as MuscleMapPainter).geometry == view,
);

MuscleMapPainter musclePainter(WidgetTester tester, BodyViewGeometry view) =>
    tester.widget<CustomPaint>(findMusclePainter(view)).painter!
        as MuscleMapPainter;

/// Global screen position of an inner point of [muscle] in [view].
Offset muscleScreenPoint(
  WidgetTester tester,
  BodyViewGeometry view,
  MuscleId muscle,
) {
  final box = tester.renderObject<RenderBox>(findMusclePainter(view));
  final size = box.size;
  final vb = view.viewBox;
  final scale = math.min(size.width / vb.width, size.height / vb.height);
  final offset = Offset(
    (size.width - vb.width * scale) / 2,
    (size.height - vb.height * scale) / 2,
  );
  final svg = innerPointOf(view, muscle);
  return box.localToGlobal((svg - vb.topLeft) * scale + offset);
}
