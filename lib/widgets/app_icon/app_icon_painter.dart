import 'dart:math' as math;

import 'package:gym_tracker/domain/settings/app_icon_style.dart';
import 'package:material_ui/material_ui.dart';

export 'package:gym_tracker/domain/settings/app_icon_style.dart';

// Designs are drawn on the 108 × 108 grid of Android adaptive icons: the
// foreground stays inside the central safe zone (radius ≈ 30), so launchers
// may crop the background to any shape.

/// Paints an [AppIconStyle] (background and/or foreground layer).
class AppIconPainter extends CustomPainter {
  const AppIconPainter(
    this.style, {
    this.paintBackground = true,
    this.paintForeground = true,
  });

  final AppIconStyle style;
  final bool paintBackground;
  final bool paintForeground;

  static const Color _red = Color(0xFFC62828);
  static const Color _darkRed = Color(0xFF7F0000);
  static const Color _white = Color(0xFFFFFFFF);
  static const Color _charcoal = Color(0xFF1E1E22);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 108, size.height / 108);
    if (paintBackground) _background(canvas);
    if (paintForeground) _foreground(canvas);
    canvas.restore();
  }

  void _background(Canvas canvas) {
    const rect = Rect.fromLTWH(0, 0, 108, 108);
    final paint = Paint();
    switch (style) {
      case AppIconStyle.classic || AppIconStyle.muscle:
        paint.shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE53935), _darkRed],
        ).createShader(rect);
      case AppIconStyle.light:
        paint.color = const Color(0xFFFFF4F2);
      case AppIconStyle.plate:
        paint.color = _charcoal;
      case AppIconStyle.kettlebell:
        paint.shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF37474F), Color(0xFF15191C)],
        ).createShader(rect);
      case AppIconStyle.progress:
        paint.shader = const LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [_darkRed, Color(0xFFFF7043)],
        ).createShader(rect);
    }
    canvas.drawRect(rect, paint);
  }

  void _foreground(Canvas canvas) {
    switch (style) {
      case AppIconStyle.classic:
        _dumbbell(canvas, _white);
      case AppIconStyle.light:
        _dumbbell(canvas, _red);
      case AppIconStyle.plate:
        _plate(canvas);
      case AppIconStyle.kettlebell:
        _kettlebell(canvas);
      case AppIconStyle.muscle:
        _torso(canvas);
      case AppIconStyle.progress:
        _progress(canvas);
    }
  }

  /// Diagonal dumbbell.
  void _dumbbell(Canvas canvas, Color color) {
    final paint = Paint()..color = color;
    canvas
      ..save()
      ..translate(54, 54)
      ..rotate(-math.pi / 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-24, -3, 24, 3),
        const Radius.circular(2),
      ),
      paint,
    );
    for (final side in [-1.0, 1.0]) {
      // inner (big) plate, outer (small) plate, end cap
      for (final (x, h, w) in [(14.0, 15.0, 7.0), (22.0, 10.0, 5.0)]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(side * x, 0),
              width: w,
              height: h * 2,
            ),
            const Radius.circular(2.5),
          ),
          paint,
        );
      }
    }
    canvas.restore();
  }

  /// Weight plate seen from the front.
  void _plate(Canvas canvas) {
    const c = Offset(54, 54);
    canvas
      ..drawCircle(c, 30, Paint()..color = _red)
      ..drawCircle(
        c,
        22,
        Paint()
          ..color = _darkRed
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    // Grip holes.
    final hole = Paint()..color = _charcoal;
    for (var i = 0; i < 3; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 3;
      canvas.drawOval(
        Rect.fromCenter(
          center: c + Offset(math.cos(a), math.sin(a)) * 15,
          width: 9,
          height: 9,
        ),
        hole,
      );
    }
    canvas
      ..drawCircle(c, 6.5, Paint()..color = const Color(0xFFBDBDBD))
      ..drawCircle(c, 3.5, hole);
  }

  void _kettlebell(Canvas canvas) {
    final paint = Paint()..color = const Color(0xFFFF5252);
    // Handle.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(38, 24, 70, 52),
        const Radius.circular(14),
      ),
      Paint()
        ..color = paint.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    // Body with flat base.
    final body = Path()
      ..addOval(Rect.fromCircle(center: const Offset(54, 61), radius: 21));
    canvas
      ..save()
      ..clipRect(const Rect.fromLTRB(0, 0, 108, 79))
      ..drawPath(body, paint)
      ..restore();
    // Highlight.
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(54, 61), radius: 15),
      math.pi * 1.1,
      math.pi * 0.35,
      false,
      Paint()
        ..color = const Color(0x66FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3,
    );
  }

  /// Front upper body (V-taper) with the chest highlighted like in the
  /// muscle map: shoulders, red chest, light-red abs.
  void _torso(Canvas canvas) {
    final skin = Paint()..color = _white;
    // Neck + trapezius.
    canvas.drawPath(
      Path()
        ..moveTo(48, 26)
        ..lineTo(60, 26)
        ..lineTo(61, 33)
        ..quadraticBezierTo(70, 36, 76, 39)
        ..lineTo(32, 39)
        ..quadraticBezierTo(38, 36, 47, 33)
        ..close(),
      skin,
    );
    // Torso: wide shoulders tapering to the waist.
    final torso = Path()
      ..moveTo(30, 42)
      ..quadraticBezierTo(31, 36, 40, 36)
      ..lineTo(68, 36)
      ..quadraticBezierTo(77, 36, 78, 42)
      ..quadraticBezierTo(77, 54, 71, 60)
      ..quadraticBezierTo(66, 72, 67, 84)
      ..lineTo(41, 84)
      ..quadraticBezierTo(42, 72, 37, 60)
      ..quadraticBezierTo(31, 54, 30, 42)
      ..close();
    canvas.drawPath(torso, skin);
    // Deltoids (light grey caps).
    final delt = Paint()..color = _white;
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(54 + side * 21, 44),
          width: 11,
          height: 14,
        ),
        delt,
      );
    }
    // Chest.
    final chest = Paint()..color = _red;
    for (final side in [-1.0, 1.0]) {
      final x = 54 + side * 1.2;
      final outer = 54 + side * 16;
      canvas.drawPath(
        Path()
          ..moveTo(x, 41)
          ..lineTo(outer - side * 1, 41)
          ..quadraticBezierTo(outer + side * 1, 50, outer - side * 4, 55)
          ..quadraticBezierTo(54 + side * 7, 58, x, 55)
          ..close(),
        chest,
      );
    }
    // Abs (2 × 3).
    final abs = Paint()..color = const Color(0xFFF4A6A6);
    for (var row = 0; row < 3; row++) {
      for (final side in [-1.0, 1.0]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(54 + side * 4.2, 62.5 + row * 6.8),
              width: 7,
              height: 5.6,
            ),
            const Radius.circular(1.8),
          ),
          abs,
        );
      }
    }
  }

  /// Rising bars with a trend line.
  void _progress(Canvas canvas) {
    final bar = Paint()..color = const Color(0xCCFFFFFF);
    for (final (i, h) in [(0, 14.0), (1, 22.0), (2, 31.0)]) {
      final x = 34 + i * 15.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 78 - h, 10, h),
          const Radius.circular(2),
        ),
        bar,
      );
    }
    final line = Paint()
      ..color = _white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        Path()
          ..moveTo(30, 56)
          ..lineTo(44, 46)
          ..lineTo(56, 50)
          ..lineTo(76, 30),
        line,
      )
      ..drawPath(
        Path()
          ..moveTo(66, 30)
          ..lineTo(76, 30)
          ..lineTo(76, 40),
        line,
      );
  }

  @override
  bool shouldRepaint(AppIconPainter old) =>
      old.style != style ||
      old.paintBackground != paintBackground ||
      old.paintForeground != paintForeground;
}

/// An app icon preview, clipped like a launcher icon.
class AppIconPreview extends StatelessWidget {
  const AppIconPreview({required this.style, this.size = 64, super.key});

  final AppIconStyle style;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * 0.24),
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: AppIconPainter(style)),
    ),
  );
}
