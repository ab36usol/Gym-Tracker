import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/domain/muscles/muscle.dart';
import 'package:gym_tracker/domain/workout/trained_side.dart';
import 'package:gym_tracker/widgets/muscle_map/body_geometry.dart';
import 'package:gym_tracker/widgets/muscle_map/muscle_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Below this width only one view is shown, with a front/back toggle.
const double kMuscleMapSideBySideMinWidth = 280;

/// Front and back view of a stylised body. Every muscle is coloured by its
/// intensity (0 = white … 1 = strong red) and can be tapped.
///
/// Paths are parsed once (see [muscleMapGeometryProvider]); repaints only
/// happen when colours/highlight change.
class MuscleMap extends ConsumerStatefulWidget {
  const MuscleMap({
    required this.intensities,
    this.oneSided = const {},
    this.onMuscleTap,
    this.highlightedMuscle,
    this.showNameLabel = true,
    super.key,
  });

  /// Intensity 0.0–1.0 per muscle; missing muscles are 0 (white).
  final Map<MuscleId, double> intensities;

  /// Muscles whose colour only applies to one half of the body.
  final Map<MuscleId, TrainedSide> oneSided;

  /// Called with the tapped muscle. Muscles are tappable even when null
  /// (then a tap only shows the muscle's name).
  final ValueChanged<MuscleId>? onMuscleTap;

  /// Muscle drawn with an accent outline.
  final MuscleId? highlightedMuscle;

  /// Shows the name of the hovered/tapped muscle below the figure.
  final bool showNameLabel;

  @override
  ConsumerState<MuscleMap> createState() => _MuscleMapState();
}

class _MuscleMapState extends ConsumerState<MuscleMap> {
  BodyView _singleView = BodyView.front;
  MuscleId? _hovered;
  MuscleId? _tapped;

  void _handleTap(MuscleId muscle) {
    setState(() => _tapped = muscle);
    widget.onMuscleTap?.call(muscle);
  }

  void _handleHover(MuscleId? muscle) {
    if (muscle != _hovered) setState(() => _hovered = muscle);
  }

  @override
  Widget build(BuildContext context) {
    final geometry = ref.watch(muscleMapGeometryProvider);
    final theme = Theme.of(context);
    final palette = _MuscleMapPalette.of(theme);

    return LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide = constraints.maxWidth >= kMuscleMapSideBySideMinWidth;
        final views = sideBySide ? BodyView.values : [_singleView];

        Widget figure(BodyView view) => switch (geometry) {
          AsyncData(:final value) => _BodyViewCanvas(
            key: ValueKey(view),
            view: view,
            geometry: value.of(view),
            intensities: widget.intensities,
            oneSided: widget.oneSided,
            highlighted: widget.highlightedMuscle,
            palette: palette,
            onTap: _handleTap,
            onHover: _handleHover,
          ),
          AsyncError(:final error) => Center(
            child: Text('Muskelbild nicht verfügbar\n$error'),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        };

        final label = _hovered ?? _tapped;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!sideBySide)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SegmentedButton<BodyView>(
                  segments: [
                    for (final v in BodyView.values)
                      ButtonSegment(value: v, label: Text(v.label)),
                  ],
                  selected: {_singleView},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) =>
                      setState(() => _singleView = s.single),
                ),
              ),
            Row(
              children: [
                for (final view in views)
                  Expanded(
                    child: Column(
                      children: [
                        if (sideBySide)
                          Text(view.label, style: theme.textTheme.labelMedium),
                        AspectRatio(
                          aspectRatio: 200 / 420,
                          child: figure(view),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (widget.showNameLabel)
              SizedBox(
                height: 28,
                child: Center(
                  child: Text(
                    label?.label ?? '',
                    key: const Key('muscleMapLabel'),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Colours that depend on the theme (muscle fills are theme-independent).
@immutable
class _MuscleMapPalette {
  const _MuscleMapPalette({
    required this.body,
    required this.outline,
    required this.highlight,
  });

  factory _MuscleMapPalette.of(ThemeData theme) {
    final dark = theme.brightness == Brightness.dark;
    return _MuscleMapPalette(
      body: dark ? const Color(0xFF5C5C5C) : const Color(0xFFC4C4C4),
      outline: dark ? const Color(0xFF2E2E2E) : const Color(0xFF8C8C8C),
      highlight: theme.colorScheme.onSurface,
    );
  }

  final Color body;
  final Color outline;
  final Color highlight;

  @override
  bool operator ==(Object other) =>
      other is _MuscleMapPalette &&
      other.body == body &&
      other.outline == outline &&
      other.highlight == highlight;

  @override
  int get hashCode => Object.hash(body, outline, highlight);
}

class _BodyViewCanvas extends StatelessWidget {
  const _BodyViewCanvas({
    required this.view,
    required this.geometry,
    required this.intensities,
    required this.oneSided,
    required this.highlighted,
    required this.palette,
    required this.onTap,
    required this.onHover,
    super.key,
  });

  final BodyView view;
  final BodyViewGeometry geometry;
  final Map<MuscleId, double> intensities;
  final Map<MuscleId, TrainedSide> oneSided;
  final MuscleId? highlighted;
  final _MuscleMapPalette palette;
  final ValueChanged<MuscleId> onTap;
  final ValueChanged<MuscleId?> onHover;

  @override
  Widget build(BuildContext context) {
    final fills = {
      for (final m in geometry.muscles.keys)
        m: muscleIntensityColor(intensities[m] ?? 0),
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final fit = _ViewBoxFit(size, geometry.viewBox);
        MuscleId? hit(Offset local) => geometry.hitTest(fit.toSvg(local));

        return Semantics(
          label: 'Muskelbild ${view.label}',
          child: MouseRegion(
            onHover: (e) => onHover(hit(e.localPosition)),
            onExit: (_) => onHover(null),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final muscle = hit(d.localPosition);
                if (muscle != null) onTap(muscle);
              },
              child: RepaintBoundary(
                child: CustomPaint(
                  size: size,
                  painter: MuscleMapPainter(
                    geometry: geometry,
                    fills: fills,
                    // The front view is mirrored: the person's left half is
                    // on the right of the picture.
                    halves: {
                      for (final MapEntry(key: muscle, value: side)
                          in oneSided.entries)
                        muscle:
                            (side == TrainedSide.left) ==
                                (view == BodyView.back)
                            ? PictureHalf.left
                            : PictureHalf.right,
                    },
                    bodyColor: palette.body,
                    outlineColor: palette.outline,
                    highlightColor: palette.highlight,
                    highlighted: highlighted,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Uniform "contain" fit of the SVG view box into the widget.
class _ViewBoxFit {
  _ViewBoxFit(Size size, Rect viewBox)
    : scale = math.min(
        size.width / viewBox.width,
        size.height / viewBox.height,
      ),
      origin = viewBox.topLeft {
    offset = Offset(
      (size.width - viewBox.width * scale) / 2,
      (size.height - viewBox.height * scale) / 2,
    );
  }

  final double scale;
  final Offset origin;
  late final Offset offset;

  Offset toSvg(Offset local) => (local - offset) / scale + origin;
}

/// Half of the picture (not of the person).
enum PictureHalf { left, right }

/// Paints one body view. Exposed for tests (`fills`).
class MuscleMapPainter extends CustomPainter {
  MuscleMapPainter({
    required this.geometry,
    required this.fills,
    required this.bodyColor,
    required this.outlineColor,
    required this.highlightColor,
    this.highlighted,
    this.halves = const {},
  });

  final BodyViewGeometry geometry;
  final Map<MuscleId, Color> fills;

  /// Muscles whose fill only covers one half (the other stays white).
  final Map<MuscleId, PictureHalf> halves;
  final Color bodyColor;
  final Color outlineColor;
  final Color highlightColor;
  final MuscleId? highlighted;

  @override
  void paint(Canvas canvas, Size size) {
    final fit = _ViewBoxFit(size, geometry.viewBox);
    canvas
      ..save()
      ..translate(fit.offset.dx, fit.offset.dy)
      ..scale(fit.scale)
      ..translate(-fit.origin.dx, -fit.origin.dy)
      ..drawPath(geometry.body, Paint()..color = bodyColor);
    final shade = geometry.shade;
    if (shade != null) {
      canvas.drawPath(
        shade,
        Paint()..color = Color.lerp(bodyColor, outlineColor, 0.45)!,
      );
    }
    final detail = geometry.detail;
    if (detail != null) {
      canvas.drawPath(
        detail,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = outlineColor,
      );
    }

    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = outlineColor;
    for (final MapEntry(key: muscle, value: path) in geometry.muscles.entries) {
      final color = fills[muscle] ?? kMuscleColorNone;
      final half = halves[muscle];
      canvas.drawPath(
        path,
        fill..color = half == null ? color : kMuscleColorNone,
      );
      if (half != null) {
        final box = geometry.viewBox;
        canvas
          ..save()
          ..clipRect(
            half == PictureHalf.left
                ? Rect.fromLTRB(box.left, box.top, box.center.dx, box.bottom)
                : Rect.fromLTRB(box.center.dx, box.top, box.right, box.bottom),
          )
          ..drawPath(path, fill..color = color)
          ..restore();
      }
      canvas.drawPath(path, stroke);
    }
    final overlay = geometry.overlay;
    if (overlay != null) {
      canvas.drawPath(
        overlay,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7
          ..strokeCap = StrokeCap.round
          ..color = outlineColor,
      );
    }
    final h = highlighted;
    if (h != null && geometry.muscles[h] != null) {
      canvas.drawPath(
        geometry.muscles[h]!,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = highlightColor,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MuscleMapPainter old) =>
      old.geometry != geometry ||
      old.highlighted != highlighted ||
      old.bodyColor != bodyColor ||
      old.outlineColor != outlineColor ||
      old.highlightColor != highlightColor ||
      !mapEquals(old.halves, halves) ||
      !mapEquals(old.fills, fills);
}
