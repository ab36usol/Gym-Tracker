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

/// An open line (contour detail), smoothed like [Shape].
class Line {
  const Line(this.points, {this.mirror = true});

  final List<Pt> points;
  final bool mirror;
}

// ---------------------------------------------------------------------------
// Head & neck: differ between front and back, so the views are easy to tell
// apart. [kHeadStyles] holds the design variants (`--head=<name>`).

class HeadStyle {
  const HeadStyle({
    required this.front,
    required this.back,
    this.frontShade = const [],
    this.backShade = const [],
    this.frontDetail = const [],
    this.backDetail = const [],
  });

  final List<Shape> front;
  final List<Shape> back;

  /// Slightly darker areas (hair, shadow under the chin).
  final List<Shape> frontShade;
  final List<Shape> backShade;

  /// Thin contour lines.
  final List<Line> frontDetail;
  final List<Line> backDetail;
}

/// One closed, smooth outline from the LEFT half: [half] runs from the top
/// centre (x = 100) to the bottom centre; the right half is mirrored. Unlike
/// a mirrored [Shape] there is no seam at the centre line.
Shape symmetric(List<Pt> half) => Shape([
  ...half,
  for (final (x, y) in half.reversed.skip(1).take(half.length - 2))
    (2 * kCenter - x, y),
], mirror: false);

// Head seen from the front: wide skull, narrower jaw, chin.
final Shape _headFront = symmetric([
  (100, 9),
  (92, 10.5),
  (86.5, 15),
  (84, 22),
  (83.8, 30),
  (85, 37),
  (87.5, 43),
  (91.5, 48.5),
  (96, 51.5),
  (100, 52.5),
]);

// Head seen from behind: rounder, no chin (the neck covers the lower part).
final Shape _headBack = symmetric([
  (100, 9),
  (92, 10.5),
  (86.5, 15),
  (84, 22),
  (83.6, 30),
  (84.6, 37),
  (86.5, 43),
  (90, 47.5),
  (100, 49),
]);

const Shape _ear = Shape([
  (83.6, 25.5),
  (81.2, 26.5),
  (80.6, 31),
  (81.4, 35.5),
  (84, 37),
]);

// Neck: narrower than the jaw, flaring into the trapezius.
final Shape _neckFront = symmetric([
  (100, 44),
  (91.5, 45),
  (91, 52),
  (89.5, 58),
  (86, 62.5),
  (80, 65.5),
  (100, 67),
]);

// From behind the neck is thicker (trapezius reaches up the neck).
final Shape _neckBack = symmetric([
  (100, 42),
  (90, 44),
  (89.6, 52),
  (87, 58),
  (82, 63),
  (100, 66),
]);

final Shape _hairCap = symmetric([
  (100, 8.8),
  (92, 10.3),
  (86.4, 14.8),
  (83.9, 22),
  (84, 27),
  (86.5, 21.5),
  (90.5, 18),
  (95.5, 16.6),
  (100, 16.3),
]);

final Shape _hairBack = symmetric([
  (100, 8.8),
  (92, 10.3),
  (86.4, 14.8),
  (83.9, 22),
  (83.7, 30),
  (84.6, 37),
  (86.8, 42.5),
  (91, 45),
  (96, 45.5),
  (100, 45.8),
]);

const Line _nose = Line([(100, 28.5), (98.6, 36), (100, 37.6)], mirror: false);
const Line _mouth = Line([
  (97.4, 43.4),
  (100, 44),
  (102.6, 43.4),
], mirror: false);
const Line _neckGroove = Line([(100, 47), (100, 58)], mirror: false);
final Shape _eyeDot = ellipse(93.6, 29.2, 1.6, 1.15);
const Line _eyeLid = Line([(91.2, 29.6), (93.6, 28.4), (96, 29.6)]);
const Line _brow = Line([(90.6, 25.6), (93.6, 24.6), (96.4, 25.4)]);
const Line _neckMuscle = Line([(90.8, 47.5), (94, 55), (97.6, 62.5)]);

final Shape _chinShadow = symmetric([
  (100, 51.8),
  (93.5, 49.8),
  (91.2, 51.5),
  (93.5, 54.5),
  (100, 56),
]);

/// The plain head before the redesign (ellipse + box neck).
final HeadStyle _current = HeadStyle(
  front: [
    ellipse(100, 30, 16, 20, mirror: false),
    const Shape([(90, 44), (110, 44), (112, 68), (88, 68)], mirror: false),
  ],
  back: [
    ellipse(100, 30, 16, 20, mirror: false),
    const Shape([(90, 44), (110, 44), (112, 68), (88, 68)], mirror: false),
  ],
);

final Map<String, HeadStyle> kHeadStyles = {
  'current': _current,
  // A: face hinted (nose, mouth), neck muscles; back: hair, neck groove.
  'a': HeadStyle(
    front: [_headFront, _ear, _neckFront],
    back: [_headBack, _ear, _neckBack],
    frontShade: [_hairCap],
    backShade: [_hairBack],
    frontDetail: const [_nose, _mouth, _neckMuscle],
    backDetail: const [
      Line([(100, 47), (100, 58)], mirror: false),
    ],
  ),
  // A1–A3: A with eyes (dots / lid lines / dots + brows).
  'a1': HeadStyle(
    front: [_headFront, _ear, _neckFront],
    back: [_headBack, _ear, _neckBack],
    frontShade: [_hairCap, _eyeDot],
    backShade: [_hairBack],
    frontDetail: const [_nose, _mouth, _neckMuscle],
    backDetail: const [_neckGroove],
  ),
  'a2': HeadStyle(
    front: [_headFront, _ear, _neckFront],
    back: [_headBack, _ear, _neckBack],
    frontShade: [_hairCap],
    backShade: [_hairBack],
    frontDetail: const [_eyeLid, _nose, _mouth, _neckMuscle],
    backDetail: const [_neckGroove],
  ),
  'a3': HeadStyle(
    front: [_headFront, _ear, _neckFront],
    back: [_headBack, _ear, _neckBack],
    frontShade: [_hairCap, _eyeDot],
    backShade: [_hairBack],
    frontDetail: const [_brow, _nose, _mouth, _neckMuscle],
    backDetail: const [_neckGroove],
  ),
  // B: no face; the hair (hairline vs. back of the head) tells the side.
  'b': HeadStyle(
    front: [_headFront, _ear, _neckFront],
    back: [_headBack, _ear, _neckBack],
    frontShade: [_hairCap],
    backShade: [_hairBack],
    frontDetail: const [_neckMuscle],
  ),
  // C: shading instead of lines: nose + shadow under the chin; hair.
  'c': HeadStyle(
    front: [_headFront, _ear, _neckFront],
    back: [_headBack, _ear, _neckBack],
    frontShade: [_hairCap, _chinShadow],
    backShade: [_hairBack],
    frontDetail: const [_nose],
  ),
};

// ---------------------------------------------------------------------------
// Silhouette below the head (shared by front and back).

final List<Shape> bodyShapes = [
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
];

// ---------------------------------------------------------------------------
// Hands, feet and contour details ([kDetailStyles], `--detail=<name>`).
// `detail` lines lie on the silhouette (under the muscles), `overlay` lines
// are drawn on top of the muscles (muscle separations).

class DetailStyle {
  const DetailStyle({
    required this.front,
    required this.back,
    this.frontDetail = const [],
    this.backDetail = const [],
    this.frontOverlay = const [],
    this.backOverlay = const [],
  });

  /// Extra silhouette shapes (hands, feet).
  final List<Shape> front;
  final List<Shape> back;
  final List<Line> frontDetail;
  final List<Line> backDetail;
  final List<Line> frontOverlay;
  final List<Line> backOverlay;
}

final Shape _oldHand = ellipse(35, 228, 6.5, 12);
const Shape _oldFoot = Shape([
  (77, 390),
  (70, 404),
  (74, 410),
  (90, 410),
  (90, 390),
]);

// Hand hanging at the side (palm forward), fingers closed.
const Shape _hand = Shape([
  (32, 212),
  (30.5, 220),
  (30, 228),
  (30.6, 236),
  (32, 243),
  (34.5, 246.5),
  (37.5, 246),
  (39.6, 241),
  (40.8, 233),
  (41, 224),
  (40.2, 215),
]);
const Shape _thumb = Shape([
  (31.5, 219),
  (28.2, 223),
  (26.6, 229),
  (27, 233),
  (28.8, 232.5),
  (30.6, 228),
  (31.2, 224),
]);
const List<Line> _fingers = [
  Line([(33.5, 237), (33.4, 243.5)]),
  Line([(35.7, 237.5), (35.8, 245.5)]),
  Line([(37.9, 237), (38.3, 243)]),
];

// Foot from the front (toes towards the viewer) and from behind (heel).
const Shape _footFront = Shape([
  (77.5, 388),
  (75.5, 396),
  (72.5, 403),
  (71.5, 408),
  (74, 411),
  (80, 412),
  (86, 412),
  (90.5, 410.5),
  (91.5, 404),
  (90.6, 396),
  (90, 388),
]);
const Shape _footBack = Shape([
  (77.5, 388),
  (76, 396),
  (76.5, 404),
  (79.5, 409),
  (84.5, 410.5),
  (89, 408),
  (91, 401),
  (90.6, 393),
  (90, 388),
]);
const List<Line> _toes = [
  Line([(78.6, 407.8), (78.6, 411.4)]),
  Line([(82.4, 408.2), (82.4, 411.8)]),
  Line([(86.2, 408), (86.2, 411.6)]),
];

const Line _kneeCap = Line([
  (77.5, 298),
  (78.6, 305.5),
  (83, 309.5),
  (87.4, 305.5),
  (88.4, 298),
]);
const Line _collarBone = Line([(97, 71.2), (86, 71.8), (73.5, 71)]);
const Line _ankle = Line([(88.6, 385.5), (90.2, 389.5), (88.8, 393)]);
const Line _achilles = Line([(84, 368), (83.8, 382), (84, 394)]);
const Line _elbow = Line([(45.5, 151), (48.5, 155), (52, 153)]);
const Line _palm = Line([(31.8, 229), (35, 231.2), (39.6, 229.6)]);
const Line _knuckles = Line([(32.4, 234.5), (36, 236), (40, 234.4)]);

const List<Line> _absLines = [
  Line([(89.2, 135.5), (94.5, 137), (100, 136)]),
  Line([(88.4, 152.5), (94.5, 154), (100, 153)]),
  Line([(88.6, 170), (94.5, 171.5), (100, 170.5)]),
];
const List<Line> _quadLines = [
  Line([(73.5, 232), (75.5, 262), (79, 288)]),
  Line([(90.5, 258), (85.5, 274), (85, 292)]),
];
const Line _calfSplit = Line([(82.5, 312), (81.5, 330), (80.5, 352)]);
const Line _hamstringSplit = Line([(82, 256), (82, 276), (82.5, 296)]);
const Line _tricepsLine = Line([
  (56.5, 108),
  (54, 122),
  (53.5, 136),
  (55.5, 143),
]);
const Line _bicepsLine = Line([(55.5, 110), (53, 126), (52.5, 140)]);
const Line _forearmLine = Line([(50.5, 160), (45, 180), (40.5, 200)]);
const List<Line> _serratus = [
  Line([(73.5, 118), (79, 121)]),
  Line([(72.6, 126), (78.5, 129)]),
  Line([(72, 134), (78, 137)]),
];
const Line _gluteLine = Line([(80, 220), (88, 233), (95, 242)]);
const Line _pecLine = Line([(96.5, 94), (86, 92.5), (74, 90)]);

final Map<String, DetailStyle> kDetailStyles = {
  'current': DetailStyle(
    front: [_oldHand, _oldFoot],
    back: [_oldHand, _oldFoot],
  ),
  // D1: new hands/feet, knees, six-pack.
  'd1': const DetailStyle(
    front: [_hand, _thumb, _footFront],
    back: [_hand, _thumb, _footBack],
    frontDetail: [..._fingers, ..._toes, _kneeCap],
    backDetail: [..._fingers],
    frontOverlay: [..._absLines],
  ),
  // D2: + collar bones, ankles, Achilles tendon, elbows, main separations.
  'd2': const DetailStyle(
    front: [_hand, _thumb, _footFront],
    back: [_hand, _thumb, _footBack],
    frontDetail: [..._fingers, ..._toes, _kneeCap, _collarBone, _ankle],
    backDetail: [..._fingers, _achilles, _elbow],
    frontOverlay: [..._absLines, ..._quadLines],
    backOverlay: [_calfSplit, _hamstringSplit, _tricepsLine],
  ),
  // D3: + palm/knuckles, biceps, forearm, serratus, glute and pec lines.
  'd3': const DetailStyle(
    front: [_hand, _thumb, _footFront],
    back: [_hand, _thumb, _footBack],
    frontDetail: [..._fingers, ..._toes, _kneeCap, _collarBone, _ankle, _palm],
    backDetail: [..._fingers, _achilles, _elbow, _knuckles],
    frontOverlay: [
      ..._absLines,
      ..._quadLines,
      _bicepsLine,
      _forearmLine,
      ..._serratus,
      _pecLine,
    ],
    backOverlay: [
      _calfSplit,
      _hamstringSplit,
      _tricepsLine,
      _forearmLine,
      _gluteLine,
    ],
  ),
};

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

/// Open Catmull-Rom spline through [pts] (end points repeated).
String openPath(List<Pt> pts) {
  if (pts.length == 2) {
    return 'M${fmt(pts[0].$1)} ${fmt(pts[0].$2)}'
        'L${fmt(pts[1].$1)} ${fmt(pts[1].$2)}';
  }
  final p = [pts.first, ...pts, pts.last];
  final b = StringBuffer('M${fmt(pts[0].$1)} ${fmt(pts[0].$2)}');
  for (var i = 1; i < p.length - 2; i++) {
    final (p0, p1, p2, p3) = (p[i - 1], p[i], p[i + 1], p[i + 2]);
    final c1 = (p1.$1 + (p2.$1 - p0.$1) / 6, p1.$2 + (p2.$2 - p0.$2) / 6);
    final c2 = (p2.$1 - (p3.$1 - p1.$1) / 6, p2.$2 - (p3.$2 - p1.$2) / 6);
    b.write(
      'C${fmt(c1.$1)} ${fmt(c1.$2)} ${fmt(c2.$1)} ${fmt(c2.$2)} '
      '${fmt(p2.$1)} ${fmt(p2.$2)}',
    );
  }
  return b.toString();
}

String linesToD(List<Line> lines) => [
  for (final l in lines) ...[
    openPath(l.points),
    if (l.mirror)
      openPath([for (final (x, y) in l.points) (2 * kCenter - x, y)]),
  ],
].join();

String buildSvg(
  String title,
  Map<String, List<Shape>> muscles, {
  required List<Shape> head,
  List<Shape> extra = const [],
  List<Shape> shade = const [],
  List<Line> detail = const [],
  List<Line> overlay = const [],
}) {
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
      '  <path id="body" fill="#C4C4C4" '
      'd="${shapesToD([...head, ...bodyShapes, ...extra])}"/>',
    );
  if (shade.isNotEmpty) {
    b.writeln('  <path id="shade" fill="#A8A8A8" d="${shapesToD(shade)}"/>');
  }
  if (detail.isNotEmpty) {
    b.writeln(
      '  <path id="detail" fill="none" stroke="#8C8C8C" stroke-width="0.9" '
      'stroke-linecap="round" d="${linesToD(detail)}"/>',
    );
  }
  for (final MapEntry(key: id, value: shapes) in muscles.entries) {
    b.writeln(
      '  <path id="$id" fill="#FFFFFF" stroke="#8C8C8C" stroke-width="0.8" '
      'd="${shapesToD(shapes)}"/>',
    );
  }
  if (overlay.isNotEmpty) {
    b.writeln(
      '  <path id="overlay" fill="none" stroke="#8C8C8C" stroke-width="0.7" '
      'stroke-linecap="round" d="${linesToD(overlay)}"/>',
    );
  }
  b.writeln('</svg>');
  return b.toString();
}

/// Head design used for the app assets.
const String kHeadStyle = 'a3';

/// Hands/feet/contour design used for the app assets.
const String kDetailStyle = 'd2';

/// Front and back SVG of a head + detail combination.
(String, String) buildViews(HeadStyle head, DetailStyle detail) => (
  buildSvg(
    'front',
    frontMuscles,
    head: head.front,
    extra: detail.front,
    shade: head.frontShade,
    detail: [...head.frontDetail, ...detail.frontDetail],
    overlay: detail.frontOverlay,
  ),
  buildSvg(
    'back',
    backMuscles,
    head: head.back,
    extra: detail.back,
    shade: head.backShade,
    detail: [...head.backDetail, ...detail.backDetail],
    overlay: detail.backOverlay,
  ),
);

/// `--head=<name>` / `--detail=<name>` pick another [kHeadStyles] entry, `--out=<dir>` another
/// output directory (design previews).
void main(List<String> args) {
  String? arg(String name) => args
      .where((a) => a.startsWith('--$name='))
      .map((a) => a.substring(name.length + 3))
      .firstOrNull;
  final style = kHeadStyles[arg('head') ?? kHeadStyle];
  final detail = kDetailStyles[arg('detail') ?? kDetailStyle];
  if (style == null || detail == null) {
    print(
      'Unknown style; heads: ${kHeadStyles.keys}, '
      'details: ${kDetailStyles.keys}',
    );
    exit(64);
  }
  final out = arg('out') ?? 'assets/muscles';
  Directory(out).createSync(recursive: true);
  final (front, back) = buildViews(style, detail);
  File('$out/front.svg').writeAsStringSync(front);
  File('$out/back.svg').writeAsStringSync(back);
  print('Wrote $out/front.svg and back.svg');
}
