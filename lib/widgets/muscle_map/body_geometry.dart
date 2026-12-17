import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:path_drawing/path_drawing.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'body_geometry.g.dart';

enum BodyView {
  front('Vorne', 'assets/muscles/front.svg'),
  back('Hinten', 'assets/muscles/back.svg');

  const BodyView(this.label, this.asset);

  final String label;
  final String asset;
}

/// Parsed, ready-to-paint paths of one body view (in SVG view box units).
class BodyViewGeometry {
  const BodyViewGeometry({
    required this.viewBox,
    required this.body,
    required this.muscles,
    this.shade,
    this.detail,
    this.overlay,
  });

  final Rect viewBox;

  /// Neutral silhouette.
  final Path body;

  /// Slightly darker areas of the silhouette (hair, shadow under the chin).
  final Path? shade;

  /// Thin contour lines (nose, ears, neck), drawn as strokes.
  final Path? detail;

  /// Lines drawn on top of the muscles (muscle separations).
  final Path? overlay;

  /// Muscle paths in paint order (later = on top).
  final Map<MuscleId, Path> muscles;

  /// Topmost muscle containing [svgPoint], or null.
  MuscleId? hitTest(Offset svgPoint) {
    for (final entry in muscles.entries.toList().reversed) {
      if (entry.value.contains(svgPoint)) return entry.key;
    }
    return null;
  }
}

class MuscleMapGeometry {
  const MuscleMapGeometry({required this.front, required this.back});

  final BodyViewGeometry front;
  final BodyViewGeometry back;

  BodyViewGeometry of(BodyView view) => switch (view) {
    BodyView.front => front,
    BodyView.back => back,
  };
}

final _viewBoxPattern = RegExp(r'viewBox="([\d.\s-]+)"');
final _pathPattern = RegExp(r'<path\b[^>]*?\bid="([^"]+)"[^>]*?\sd="([^"]+)"');

/// Parses our own generated SVGs (see tool/generate_muscle_svgs.dart).
/// Throws [FormatException] for unknown path ids or a missing body.
BodyViewGeometry parseBodySvg(String svg) {
  final vb = _viewBoxPattern.firstMatch(svg);
  if (vb == null) throw const FormatException('SVG without viewBox');
  final n = vb
      .group(1)!
      .trim()
      .split(RegExp(r'\s+'))
      .map(double.parse)
      .toList();
  final viewBox = Rect.fromLTWH(n[0], n[1], n[2], n[3]);

  Path? body;
  Path? shade;
  Path? detail;
  Path? overlay;
  final muscles = <MuscleId, Path>{};
  for (final m in _pathPattern.allMatches(svg)) {
    final id = m.group(1)!;
    final path = parseSvgPathData(m.group(2)!);
    switch (id) {
      case 'body':
        body = path;
        continue;
      case 'shade':
        shade = path;
        continue;
      case 'detail':
        detail = path;
        continue;
      case 'overlay':
        overlay = path;
        continue;
    }
    final muscle = MuscleId.tryParse(id);
    if (muscle == null) throw FormatException('Unknown muscle path id "$id"');
    muscles[muscle] = path;
  }
  if (body == null) throw const FormatException('SVG without body path');
  return BodyViewGeometry(
    viewBox: viewBox,
    body: body,
    muscles: muscles,
    shade: shade,
    detail: detail,
    overlay: overlay,
  );
}

/// Loads and parses both SVGs once; kept for the app's lifetime.
@Riverpod(keepAlive: true)
Future<MuscleMapGeometry> muscleMapGeometry(Ref ref) async {
  final [front, back] = await Future.wait([
    rootBundle.loadString(BodyView.front.asset),
    rootBundle.loadString(BodyView.back.asset),
  ]);
  return MuscleMapGeometry(
    front: parseBodySvg(front),
    back: parseBodySvg(back),
  );
}
