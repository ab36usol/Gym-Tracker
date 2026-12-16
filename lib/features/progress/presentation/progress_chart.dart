import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Weekly line chart of one metric. New records are drawn as larger, amber
/// dots. Gets at most a few hundred points (one per week).
class ProgressChart extends StatelessWidget {
  const ProgressChart({required this.points, required this.metric, super.key});

  final List<ChartPoint> points;
  final ProgressMetric metric;

  static final DateFormat _axisDate = DateFormat('dd.MM.', 'de_DE');

  String _value(double v) => metric == ProgressMetric.volume
      ? formatVolume(v)
      : formatCalculatedWeight(v);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final record = Colors.amber.shade700;
    final labelStyle = theme.textTheme.labelSmall!.copyWith(
      color: scheme.onSurfaceVariant,
    );

    final ys = points.map((p) => p.y);
    final minY = ys.reduce(math.min);
    final maxY = ys.reduce(math.max);
    // Some headroom; volumes start at 0, weights a bit below the minimum.
    final span = math.max(maxY - minY, maxY * 0.1);
    final lower = metric == ProgressMetric.volume
        ? 0.0
        : math.max(0, minY - span * 0.25).toDouble();
    final upper = maxY + span * 0.15;
    final maxX = points.last.x;
    final xInterval = math.max(1, (maxX / 4).ceilToDouble()).toDouble();

    return RepaintBoundary(
      child: LineChart(
        LineChartData(
          minX: -0.3,
          maxX: maxX + 0.3,
          minY: lower,
          maxY: upper,
          clipData: const FlClipData.all(),
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: scheme.outlineVariant.withValues(alpha: 0.5),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                getTitlesWidget: (value, meta) =>
                    value == meta.min || value == meta.max
                    ? const SizedBox.shrink()
                    : SideTitleWidget(
                        meta: meta,
                        child: Text(
                          formatNumber(value, decimals: 0),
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
                getTitlesWidget: (value, meta) {
                  if (value < 0 || value > maxX + 0.01) {
                    return const SizedBox.shrink();
                  }
                  final first = points.first.weekStart;
                  final day = DateTime(
                    first.year,
                    first.month,
                    first.day + (value * 7).round(),
                  );
                  return SideTitleWidget(
                    meta: meta,
                    child: Text(_axisDate.format(day), style: labelStyle),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipColor: (_) => scheme.inverseSurface,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    '${formatWeekOfYear(points[s.spotIndex].weekStart)} · '
                    'ab ${formatShortDate(points[s.spotIndex].weekStart)}\n',
                    theme.textTheme.labelSmall!.copyWith(
                      color: scheme.onInverseSurface,
                    ),
                    children: [
                      TextSpan(
                        text: _value(s.y),
                        style: theme.textTheme.labelLarge!.copyWith(
                          color: scheme.onInverseSurface,
                        ),
                      ),
                      if (points[s.spotIndex].isRecord)
                        TextSpan(
                          text: '  Rekord',
                          style: theme.textTheme.labelSmall!.copyWith(
                            color: Colors.amber.shade300,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (final p in points) FlSpot(p.x, p.y)],
              preventCurveOverShooting: true,
              isCurved: points.length > 2,
              curveSmoothness: 0.2,
              color: scheme.primary,
              barWidth: 3,
              belowBarData: BarAreaData(
                show: true,
                color: scheme.primary.withValues(alpha: 0.10),
              ),
              dotData: FlDotData(
                getDotPainter: (spot, _, _, index) => points[index].isRecord
                    ? FlDotCirclePainter(
                        radius: 5.5,
                        color: record,
                        strokeColor: scheme.surface,
                        strokeWidth: 2,
                      )
                    : FlDotCirclePainter(
                        radius: 3.5,
                        color: scheme.primary,
                        strokeColor: scheme.surface,
                        strokeWidth: 1.5,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
