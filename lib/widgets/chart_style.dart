import 'package:fl_chart/fl_chart.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

// Shared look of the line charts (progress per exercise, body data):
// horizontal grid only, value labels left, dates below, dark tooltip.

final DateFormat _axisDate = DateFormat('dd.MM.', 'de_DE');

FlGridData chartGrid(ColorScheme scheme) => FlGridData(
  drawVerticalLine: false,
  getDrawingHorizontalLine: (_) => FlLine(
    color: scheme.outlineVariant.withValues(alpha: 0.5),
    strokeWidth: 1,
  ),
);

/// Whole numbers (or [leftLabel]) on the left (not at the very
/// top/bottom), dates below. [dateAt] maps an x value to its day; x outside
/// 0…[maxX] stays empty.
FlTitlesData chartTitles(
  ThemeData theme, {
  required double leftReservedSize,
  required double maxX,
  required double xInterval,
  required DateTime Function(double x) dateAt,
  String Function(double value)? leftLabel,
}) {
  final labelStyle = theme.textTheme.labelSmall!.copyWith(
    color: theme.colorScheme.onSurfaceVariant,
  );
  return FlTitlesData(
    topTitles: const AxisTitles(),
    rightTitles: const AxisTitles(),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: leftReservedSize,
        getTitlesWidget: (value, meta) => value == meta.min || value == meta.max
            ? const SizedBox.shrink()
            : SideTitleWidget(
                meta: meta,
                child: Text(
                  leftLabel?.call(value) ?? formatNumber(value, decimals: 0),
                  style: labelStyle,
                ),
              ),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 26,
        interval: xInterval,
        getTitlesWidget: (value, meta) => value < 0 || value > maxX + 0.01
            ? const SizedBox.shrink()
            : SideTitleWidget(
                meta: meta,
                child: Text(_axisDate.format(dateAt(value)), style: labelStyle),
              ),
      ),
    ),
  );
}

/// Dark tooltip; [items] returns one entry per touched spot (null = none).
LineTouchData chartTouch(
  ColorScheme scheme,
  List<LineTooltipItem?> Function(List<LineBarSpot> spots) items,
) => LineTouchData(
  touchTooltipData: LineTouchTooltipData(
    fitInsideHorizontally: true,
    fitInsideVertically: true,
    getTooltipColor: (_) => scheme.inverseSurface,
    getTooltipItems: items,
  ),
);

/// Tooltip text: small [heading] line, larger [value], optional [extra].
LineTooltipItem chartTooltip(
  ThemeData theme,
  String heading,
  String value, {
  List<TextSpan> extra = const [],
}) {
  final color = theme.colorScheme.onInverseSurface;
  return LineTooltipItem(
    '$heading\n',
    theme.textTheme.labelSmall!.copyWith(color: color),
    children: [
      TextSpan(
        text: value,
        style: theme.textTheme.labelLarge!.copyWith(color: color),
      ),
      ...extra,
    ],
  );
}
