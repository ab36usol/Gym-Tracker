import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/calculations/records.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/features/workout/application/workout_providers.dart';
import 'package:material_ui/material_ui.dart';

/// How long a celebration stays visible.
const Duration kCelebrationDuration = Duration(milliseconds: 3500);

/// Shows a banner with confetti whenever [recordCelebrationProvider] reports
/// a new personal record. Place it on top of the workout list (Stack).
class RecordCelebrationOverlay extends ConsumerStatefulWidget {
  const RecordCelebrationOverlay({required this.exerciseNames, super.key});

  /// Exercise names by id (for the banner title).
  final Map<int, String> exerciseNames;

  @override
  ConsumerState<RecordCelebrationOverlay> createState() =>
      _RecordCelebrationOverlayState();
}

class _RecordCelebrationOverlayState
    extends ConsumerState<RecordCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(
        vsync: this,
        duration: kCelebrationDuration,
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) setState(() => _event = null);
      });

  RecordCelebrationEvent? _event;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _show(RecordCelebrationEvent event) {
    setState(() => _event = event);
    _controller.forward(from: 0);
    // Platform-neutral API; no-op where unsupported (Windows).
    HapticFeedback.mediumImpact().ignore();
  }

  void _dismiss() {
    _controller.stop();
    setState(() => _event = null);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(recordCelebrationProvider, (_, event) {
      if (event != null) _show(event);
    });
    final event = _event;
    if (event == null) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        // Fade/slide in during the first 8 %, out during the last 10 %.
        final visible = t < 0.08
            ? Curves.easeOutBack.transform(t / 0.08).clamp(0.0, 1.0)
            : t > 0.9
            ? 1 - (t - 0.9) / 0.1
            : 1.0;
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _ConfettiPainter(progress: t, seed: event.id),
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: 12,
              child: Opacity(
                opacity: visible,
                child: Transform.translate(
                  offset: Offset(0, -24 * (1 - visible)),
                  child: _RecordBanner(
                    title: widget.exerciseNames[event.exerciseId] ?? 'Übung',
                    records: event.records,
                    onTap: _dismiss,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RecordBanner extends StatelessWidget {
  const _RecordBanner({
    required this.title,
    required this.records,
    required this.onTap,
  });

  final String title;
  final List<SetRecord> records;
  final VoidCallback onTap;

  static String _format(SetRecord r) {
    String format(double v) => switch (r.kind) {
      RecordKind.weight => formatWeight(v),
      RecordKind.oneRepMax => formatCalculatedWeight(v),
      RecordKind.duration => formatSetDuration(v.round()),
      RecordKind.distance => formatDistance(v.round()),
    };
    return '${r.kind.label}: ${format(r.value)} (+${format(r.improvement)})';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      key: const Key('recordBanner'),
      elevation: 6,
      color: const Color(0xFFFFF8E1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              const Icon(
                Icons.emoji_events,
                size: 40,
                color: Color(0xFFFFA000),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Neuer Rekord! $title',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: const Color(0xFF5D4037),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    for (final r in records)
                      Text(
                        _format(r),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF5D4037),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Simple confetti burst from the top centre (no package needed).
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.progress, required int seed})
    : _pieces = _generate(seed);

  final double progress;
  final List<_Piece> _pieces;

  static const _colors = [
    Color(0xFFC62828),
    Color(0xFFFFA000),
    Color(0xFF1E88E5),
    Color(0xFF43A047),
    Color(0xFFFFEB3B),
  ];

  static List<_Piece> _generate(int seed) {
    final random = math.Random(seed);
    return [
      for (var i = 0; i < 60; i++)
        _Piece(
          angle: -math.pi / 2 + (random.nextDouble() - 0.5) * math.pi * 0.9,
          speed: 0.55 + random.nextDouble() * 0.6,
          spin: (random.nextDouble() - 0.5) * 18,
          color: _colors[i % _colors.length],
          size: 5 + random.nextDouble() * 5,
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Burst lasts the first 70 % of the animation.
    final t = (progress / 0.7).clamp(0.0, 1.0);
    if (t >= 1) return;
    final origin = Offset(size.width / 2, 40);
    final scale = size.shortestSide;
    final paint = Paint();
    for (final p in _pieces) {
      final dx = math.cos(p.angle) * p.speed * scale * t;
      final dy = math.sin(p.angle) * p.speed * scale * t + 1.4 * scale * t * t;
      paint.color = p.color.withValues(alpha: 1 - t);
      canvas
        ..save()
        ..translate(origin.dx + dx, origin.dy + dy)
        ..rotate(p.spin * t)
        ..drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.5,
          ),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.progress != progress;
}

class _Piece {
  const _Piece({
    required this.angle,
    required this.speed,
    required this.spin,
    required this.color,
    required this.size,
  });

  final double angle;
  final double speed;
  final double spin;
  final Color color;
  final double size;
}
