import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Metal of a badge rim. `null` tier = special one-off badge (accent rim).
enum BadgeTier {
  bronze([Color(0xFFF6C08F), Color(0xFFB4652A), Color(0xFF7A3E12)]),
  silver([Color(0xFFFFFFFF), Color(0xFFB8BEC4), Color(0xFF6E767D)]),
  gold([Color(0xFFFFF3A6), Color(0xFFF2B91B), Color(0xFF9A6A00)]),
  platinum([Color(0xFFF2FDFF), Color(0xFF8FE3F0), Color(0xFF3A8EA0)]);

  const BadgeTier(this.metal);

  /// Highlight, base and shadow colour of the rim.
  final List<Color> metal;

  int get stars => index + 1;
}

/// How a badge is shown.
enum BadgeState { unlocked, locked, secret }

/// What is drawn in the middle: a Material icon or a short text ("100").
sealed class BadgeEmblem {
  const BadgeEmblem();
}

class IconEmblem extends BadgeEmblem {
  const IconEmblem(this.icon);

  final IconData icon;
}

class TextEmblem extends BadgeEmblem {
  const TextEmblem(this.text);

  final String text;
}

/// Hexagonal medal: metal rim (tier), coloured face (category accent),
/// emblem, tier stars and ribbon. Drawn on a 100 × 100 grid.
class AchievementBadgePainter extends CustomPainter {
  const AchievementBadgePainter({
    required this.emblem,
    required this.accent,
    this.tier,
    this.state = BadgeState.unlocked,
  });

  final BadgeEmblem emblem;
  final Color accent;
  final BadgeTier? tier;
  final BadgeState state;

  static const Offset _center = Offset(50, 45);

  bool get _unlocked => state == BadgeState.unlocked;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100, size.height / 100);
    if (_unlocked) _ribbon(canvas);
    _rim(canvas);
    _face(canvas);
    _emblem(canvas);
    if (_unlocked && tier != null) _stars(canvas);
    if (_unlocked && tier == BadgeTier.platinum) _sparkles(canvas);
    if (state == BadgeState.locked) _lock(canvas);
    canvas.restore();
  }

  /// Pointy-top hexagon with slightly rounded corners.
  static Path _hexagon(Offset c, double r, {double round = 0.12}) {
    final points = [
      for (var i = 0; i < 6; i++)
        c +
            Offset(
              r * math.cos(math.pi / 3 * i - math.pi / 2),
              r * math.sin(math.pi / 3 * i - math.pi / 2),
            ),
    ];
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final p = points[i];
      final prev = points[(i + 5) % 6];
      final next = points[(i + 1) % 6];
      final a = Offset.lerp(p, prev, round)!;
      final b = Offset.lerp(p, next, round)!;
      if (i == 0) {
        path.moveTo(a.dx, a.dy);
      } else {
        path.lineTo(a.dx, a.dy);
      }
      path.quadraticBezierTo(p.dx, p.dy, b.dx, b.dy);
    }
    return path..close();
  }

  static Color _grey(Color c) {
    final l = (0.299 * c.r + 0.587 * c.g + 0.114 * c.b).clamp(0.0, 1.0);
    return Color.from(alpha: c.a, red: l, green: l, blue: l);
  }

  List<Color> get _metal {
    final colors =
        tier?.metal ??
        [
          Color.lerp(accent, Colors.white, 0.55)!,
          accent,
          Color.lerp(accent, Colors.black, 0.45)!,
        ];
    return _unlocked ? colors : [for (final c in colors) _grey(c)];
  }

  Color get _accent => switch (state) {
    BadgeState.unlocked => accent,
    BadgeState.locked => Color.lerp(_grey(accent), Colors.white, 0.25)!,
    BadgeState.secret => const Color(0xFF37474F),
  };

  void _ribbon(Canvas canvas) {
    final dark = Color.lerp(accent, Colors.black, 0.35)!;
    for (final side in [-1.0, 1.0]) {
      final x = 50 + side * 13;
      final path = Path()
        ..moveTo(x - 8, 70)
        ..lineTo(x + 8, 70)
        ..lineTo(x + 8 + side * 4, 97)
        ..lineTo(x + side * 4, 90)
        ..lineTo(x - 8 + side * 4, 97)
        ..close();
      canvas.drawPath(path, Paint()..color = side < 0 ? accent : dark);
    }
  }

  void _rim(Canvas canvas) {
    final metal = _metal;
    final rect = Rect.fromCircle(center: _center, radius: 44);
    // Soft drop shadow.
    canvas.drawPath(
      _hexagon(_center + const Offset(0, 2.5), 44),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    canvas.drawPath(
      _hexagon(_center, 44),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [metal[0], metal[1], metal[2]],
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );
    // Bevel: thin inner line.
    canvas.drawPath(
      _hexagon(_center, 39.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = metal[2].withValues(alpha: 0.6),
    );
  }

  void _face(Canvas canvas) {
    final face = _hexagon(_center, 37);
    final rect = Rect.fromCircle(center: _center, radius: 37);
    final color = _accent;
    canvas.drawPath(
      face,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4),
          radius: 1.1,
          colors: [
            Color.lerp(color, Colors.white, 0.28)!,
            color,
            Color.lerp(color, Colors.black, 0.3)!,
          ],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );
    // Glossy highlight across the upper half.
    canvas
      ..save()
      ..clipPath(face)
      ..drawOval(
        Rect.fromCenter(center: const Offset(40, 18), width: 90, height: 44),
        Paint()..color = Colors.white.withValues(alpha: 0.13),
      )
      ..restore();
  }

  void _emblem(Canvas canvas) {
    final color = switch (state) {
      BadgeState.unlocked => Colors.white,
      BadgeState.locked => Colors.white.withValues(alpha: 0.75),
      BadgeState.secret => Colors.white.withValues(alpha: 0.85),
    };
    final shadow = [
      Shadow(
        color: Colors.black.withValues(alpha: 0.35),
        offset: const Offset(0, 1.5),
        blurRadius: 2,
      ),
    ];
    final TextSpan span;
    if (state == BadgeState.secret) {
      span = TextSpan(
        text: '?',
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 40,
          fontWeight: FontWeight.w700,
          color: color,
          shadows: shadow,
        ),
      );
    } else {
      span = switch (emblem) {
        IconEmblem(:final icon) => TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: 40,
            color: color,
            shadows: shadow,
          ),
        ),
        TextEmblem(:final text) => TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: text.length <= 2 ? 30 : (text.length == 3 ? 26 : 21),
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
            color: color,
            shadows: shadow,
          ),
        ),
      };
    }
    final painter = TextPainter(text: span, textDirection: TextDirection.ltr)
      ..layout();
    // Leave room for the stars below.
    final dy = tier != null && _unlocked ? -4.0 : 0.0;
    painter.paint(
      canvas,
      _center + Offset(-painter.width / 2, -painter.height / 2 + dy),
    );
    painter.dispose();
  }

  static Path _star(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? r : r * 0.45;
      final angle = math.pi / 5 * i - math.pi / 2;
      final p = c + Offset(radius * math.cos(angle), radius * math.sin(angle));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  void _stars(Canvas canvas) {
    final count = tier!.stars;
    const spacing = 10.5;
    final start = 50 - spacing * (count - 1) / 2;
    final fill = Paint()..color = tier!.metal[0];
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = tier!.metal[2];
    for (var i = 0; i < count; i++) {
      final star = _star(Offset(start + i * spacing, 70), 4.6);
      canvas
        ..drawPath(star, fill)
        ..drawPath(star, edge);
    }
  }

  void _sparkles(Canvas canvas) {
    final paint = Paint()..color = Colors.white;
    for (final (c, r) in [
      (const Offset(14, 16), 4.0),
      (const Offset(88, 24), 3.0),
      (const Offset(84, 70), 2.4),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - r * 2)
          ..quadraticBezierTo(c.dx, c.dy, c.dx + r * 2, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r * 2)
          ..quadraticBezierTo(c.dx, c.dy, c.dx - r * 2, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r * 2),
        paint,
      );
    }
  }

  void _lock(Canvas canvas) {
    const c = Offset(76, 76);
    canvas
      ..drawCircle(c, 11, Paint()..color = const Color(0xFF455A64))
      ..drawCircle(
        c,
        11,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c + const Offset(0, 2), width: 10, height: 8),
          const Radius.circular(1.5),
        ),
        Paint()..color = Colors.white,
      )
      ..drawArc(
        Rect.fromCenter(center: c + const Offset(0, -2), width: 7, height: 8),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = Colors.white,
      );
  }

  @override
  bool shouldRepaint(AchievementBadgePainter old) =>
      old.emblem != emblem ||
      old.accent != accent ||
      old.tier != tier ||
      old.state != state;
}
