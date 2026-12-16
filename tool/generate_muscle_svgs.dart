// Generates assets/muscles/front.svg and assets/muscles/back.svg.
//
//   dart run tool/generate_muscle_svgs.dart
//
// Own, stylised artwork: every shape is defined by a few control points for
// the LEFT half of the figure (x < 100 in a 200 × 420 view box). Shapes are
// mirrored at x = 100 and smoothed with a closed Catmull-Rom spline.
// Each muscle becomes ONE <path id="<MuscleId.name>"> (both sides as
// sub-paths); the neutral body silhouette is <path id="body">.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math' as math;

typedef Pt = (double, double);

const double kWidth = 200;
const double kHeight = 420;
const double kCenter = kWidth / 2;

class Shape {
  const Shape(this.points, {this.mirror = true, this.smooth = true});

  final List<Pt> points;
  final bool mirror;
  final bool smooth;
}

Shape ellipse(
  double cx,
  double cy,
  double rx,
  double ry, {
  bool mirror = true,
}) {
  const n = 12;
  return Shape([
    for (var i = 0; i < n; i++)
      (
        cx + rx * math.cos(2 * math.pi * i / n),
        cy + ry * math.sin(2 * math.pi * i / n),
      ),
  ], mirror: mirror);
}

// ---------------------------------------------------------------------------
// Silhouette (shared by front and back).

final List<Shape> bodyShapes = [
  ellipse(100, 30, 16, 20, mirror: false), // head
  const Shape([
    (90, 44),
    (110, 44),
    (112, 68),
    (88, 68),
  ], mirror: false), // neck
  // Torso left half incl. shoulder.
  const Shape([
    (100, 60),
    (88, 62),
    (72, 68),
    (60, 74),
    (54, 86),
    (60, 104),
    (66, 128),
    (68, 160),
    (70, 186),
    (66, 206),
    (100, 214),
  ]),
  // Upper arm.
  const Shape([
    (60, 76),
    (50, 82),
    (45, 104),
    (42, 132),
    (44, 152),
    (56, 154),
    (60, 130),
    (64, 104),
  ]),
  // Forearm.
  const Shape([
    (44, 150),
    (38, 172),
    (33, 200),
    (32, 214),
    (40, 216),
    (46, 196),
    (54, 170),
    (57, 152),
  ]),
  ellipse(35, 228, 6.5, 12), // hand
  // Thigh.
  const Shape([
    (66, 200),
    (64, 230),
    (66, 262),
    (70, 292),
    (74, 306),
    (92, 306),
    (95, 280),
    (99, 246),
    (100, 214),
  ]),
  // Lower leg.
  const Shape([
    (73, 300),
    (68, 326),
    (70, 352),
    (75, 382),
    (78, 394),
    (88, 394),
    (90, 368),
    (93, 336),
    (93, 302),
  ]),
  // Foot.
  const Shape([(77, 390), (70, 404), (74, 410), (90, 410), (90, 390)]),
];

// ---------------------------------------------------------------------------
// Muscles – front view.

final Map<String, List<Shape>> frontMuscles = {
  'traps': [
    const Shape([(92, 58), (80, 64), (70, 70), (84, 70), (93, 66)]),
  ],
  'frontDelts': [
    const Shape([(70, 72), (62, 76), (58, 86), (60, 100), (66, 96), (72, 84)]),
  ],
  'sideDelts': [
    const Shape([(60, 76), (53, 84), (51, 98), (57, 100), (58, 86)]),
  ],
  'chest': [
    const Shape([
      (98, 76),
      (86, 74),
      (74, 78),
      (68, 88),
      (68, 100),
      (76, 110),
      (90, 112),
      (98, 106),
      (99, 90),
    ]),
  ],
  'biceps': [
    const Shape([
      (60, 104),
      (53, 106),
      (48, 122),
      (47, 140),
      (53, 148),
      (58, 138),
      (62, 120),
    ]),
  ],
  'forearms': [
    const Shape([
      (47, 156),
      (41, 172),
      (36, 198),
      (38, 210),
      (45, 200),
      (51, 178),
      (55, 158),
    ]),
  ],
  'abs': [
    const Shape([
      (100, 116),
      (91, 117),
      (88, 140),
      (88, 168),
      (91, 190),
      (100, 198),
      (100, 170),
      (100, 142),
    ]),
  ],
  'obliques': [
    const Shape([
      (86, 116),
      (73, 114),
      (70, 136),
      (71, 164),
      (76, 188),
      (87, 186),
      (86, 150),
    ]),
  ],
  'quads': [
    const Shape([
      (69, 214),
      (67, 240),
      (70, 270),
      (76, 294),
      (88, 296),
      (91, 276),
      (90, 246),
      (84, 222),
    ]),
  ],
  'adductors': [
    const Shape([
      (89, 222),
      (93, 246),
      (97, 268),
      (99, 250),
      (99, 236),
      (99, 224),
    ]),
  ],
  'calves': [
    const Shape([
      (75, 310),
      (70, 332),
      (72, 358),
      (80, 366),
      (85, 340),
      (83, 314),
    ]),
  ],
};

// ---------------------------------------------------------------------------
// Muscles – back view.

final Map<String, List<Shape>> backMuscles = {
  'traps': [
    const Shape([
      (100, 56),
      (90, 62),
      (74, 70),
      (80, 78),
      (90, 96),
      (95, 116),
      (100, 132),
      (100, 110),
      (100, 84),
    ]),
  ],
  'rearDelts': [
    const Shape([(72, 72), (63, 75), (58, 86), (60, 100), (67, 95), (73, 84)]),
  ],
  'sideDelts': [
    const Shape([(60, 76), (53, 84), (51, 98), (57, 100), (58, 86)]),
  ],
  'triceps': [
    const Shape([
      (61, 104),
      (53, 106),
      (47, 122),
      (46, 142),
      (52, 150),
      (58, 140),
      (62, 122),
    ]),
  ],
  'forearms': [
    const Shape([
      (47, 156),
      (41, 172),
      (36, 198),
      (38, 210),
      (45, 200),
      (51, 178),
      (55, 158),
    ]),
  ],
  'lats': [
    const Shape([
      (82, 84),
      (70, 96),
      (67, 120),
      (71, 150),
      (82, 170),
      (93, 162),
      (93, 136),
      (88, 106),
    ]),
  ],
  'lowerBack': [
    const Shape([
      (100, 140),
      (95, 144),
      (92, 166),
      (92, 190),
      (100, 198),
      (100, 180),
      (100, 160),
    ]),
  ],
  'glutes': [
    const Shape([
      (99, 204),
      (84, 202),
      (70, 212),
      (68, 232),
      (78, 248),
      (94, 248),
      (99, 234),
    ]),
  ],
  'hamstrings': [
    const Shape([
      (70, 250),
      (69, 270),
      (73, 292),
      (82, 300),
      (91, 294),
      (94, 270),
      (95, 254),
      (84, 254),
    ]),
  ],
  'calves': [
    const Shape([
      (75, 310),
      (70, 330),
      (72, 354),
      (80, 364),
      (88, 356),
      (92, 332),
      (90, 312),
      (83, 308),
    ]),
  ],
};

// ---------------------------------------------------------------------------

double signedArea(List<Pt> pts) {
  var a = 0.0;
  for (var i = 0; i < pts.length; i++) {
    final (x1, y1) = pts[i];
    final (x2, y2) = pts[(i + 1) % pts.length];
    a += x1 * y2 - x2 * y1;
  }
  return a / 2;
}

/// All sub-paths get the same winding so that overlapping shapes never
/// cancel each other out with the non-zero fill rule.
List<Pt> clockwise(List<Pt> pts) =>
    signedArea(pts) < 0 ? pts.reversed.toList() : pts;

String fmt(double v) => v.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');

/// Closed Catmull-Rom spline through [pts] as cubic Béziers.
String smoothPath(List<Pt> pts) {
  final n = pts.length;
  final b = StringBuffer('M${fmt(pts[0].$1)} ${fmt(pts[0].$2)}');
  for (var i = 0; i < n; i++) {
    final p0 = pts[(i - 1 + n) % n];
    final p1 = pts[i];
    final p2 = pts[(i + 1) % n];
    final p3 = pts[(i + 2) % n];
    const t = 6.0; // 6 = standard Catmull-Rom tension
    final c1 = (p1.$1 + (p2.$1 - p0.$1) / t, p1.$2 + (p2.$2 - p0.$2) / t);
    final c2 = (p2.$1 - (p3.$1 - p1.$1) / t, p2.$2 - (p3.$2 - p1.$2) / t);
    b.write(
      'C${fmt(c1.$1)} ${fmt(c1.$2)} ${fmt(c2.$1)} ${fmt(c2.$2)} '
      '${fmt(p2.$1)} ${fmt(p2.$2)}',
    );
  }
  return '${b}Z';
}

String polygonPath(List<Pt> pts) =>
    '${[for (final (i, p) in pts.indexed) '${i == 0 ? 'M' : 'L'}${fmt(p.$1)} ${fmt(p.$2)}'].join()}Z';

String shapesToD(List<Shape> shapes) {
  final parts = <String>[];
  for (final s in shapes) {
    final variants = [
      s.points,
      if (s.mirror)
        [for (final (x, y) in s.points.reversed) (2 * kCenter - x, y)],
    ];
    for (final v in variants) {
      final pts = clockwise(v);
      parts.add(s.smooth ? smoothPath(pts) : polygonPath(pts));
    }
  }
  return parts.join();
}

String buildSvg(String title, Map<String, List<Shape>> muscles) {
  final b = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<!-- GENERATED by tool/generate_muscle_svgs.dart - do not edit. -->',
    )
    ..writeln('<!-- Own stylised artwork for Gym Tracker ($title view). -->')
    ..writeln(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${fmt(kWidth)} ${fmt(kHeight)}">',
    )
    ..writeln(
      '  <path id="body" fill="#C4C4C4" d="${shapesToD(bodyShapes)}"/>',
    );
  for (final MapEntry(key: id, value: shapes) in muscles.entries) {
    b.writeln(
      '  <path id="$id" fill="#FFFFFF" stroke="#8C8C8C" stroke-width="0.8" '
      'd="${shapesToD(shapes)}"/>',
    );
  }
  b.writeln('</svg>');
  return b.toString();
}

void main() {
  Directory('assets/muscles').createSync(recursive: true);
  File('assets/muscles/front.svg')
      .writeAsStringSync(buildSvg('front', frontMuscles));
  File('assets/muscles/back.svg')
      .writeAsStringSync(buildSvg('back', backMuscles));
  print('Wrote assets/muscles/front.svg and back.svg');
}
