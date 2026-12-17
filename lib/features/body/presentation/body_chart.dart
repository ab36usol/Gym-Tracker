import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/widgets/chart_style.dart';
import 'package:material_ui/material_ui.dart';

/// Line chart of one body metric: x = days since the first entry (gaps stay
/// visible), dots = measurements, optional thick line = 7-day average.
class BodyChart extends StatelessWidget {
  const BodyChart({
    required this.series,
    required this.metric,
    this.average,
    super.key,
  });

  /// Sorted oldest first, not empty.
  final List<BodyEntry> series;
  final BodyMetric metric;

  /// Same length as [series]; null = no average line.
  final List<double>? average;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final first = series.first.date;
    final xs = [for (final e in series) daysSince(first, e.date)];
    final ys = series.map((e) => e.value);
    final minY = ys.reduce(math.min);
    final maxY = ys.reduce(math.max);
    // At least ±1 unit around flat series, otherwise 20 % headroom.
    final pad = math.max((maxY - minY) * 0.2, 1);
    final maxX = math.max(xs.last, 1).toDouble();
    final xInterval = math.max(1, (maxX / 4).ceilToDouble()).toDouble();
    final hasAverage = average != null;

    return RepaintBoundary(
      child: LineChart(
        LineChartData(
          minX: -maxX * 0.03,
          maxX: maxX * 1.03,
          minY: minY - pad,
          maxY: maxY + pad,
          clipData: const FlClipData.all(),
          gridData: chartGrid(scheme),
          borderData: FlBorderData(show: false),
          titlesData: chartTitles(
            theme,
            leftReservedSize: 40,
            maxX: maxX,
            xInterval: xInterval,
            dateAt: (x) =>
                DateTime(first.year, first.month, first.day + x.round()),
          ),
          lineTouchData: chartTouch(
            scheme,
            (spots) => [
              for (final s in spots)
                // Only the measurement line gets a tooltip.
                s.barIndex == (hasAverage ? 1 : 0)
                    ? chartTooltip(
                        theme,
                        formatShortDate(series[s.spotIndex].date),
                        formatBodyValue(s.y, metric.unit),
                      )
                    : null,
            ],
          ),
          lineBarsData: [
            if (hasAverage)
              LineChartBarData(
                spots: [
                  for (final (i, x) in xs.indexed) FlSpot(x, average![i]),
                ],
                isCurved: true,
                curveSmoothness: 0.25,
                preventCurveOverShooting: true,
                color: scheme.primary,
                barWidth: 3,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  color: scheme.primary.withValues(alpha: 0.08),
                ),
              ),
            LineChartBarData(
              spots: [
                for (final (i, x) in xs.indexed) FlSpot(x, series[i].value),
              ],
              // With an average the raw values are only dots.
              color: hasAverage
                  ? scheme.primary.withValues(alpha: 0)
                  : scheme.primary,
              barWidth: hasAverage ? 0 : 3,
              dotData: FlDotData(
                getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                  radius: 3.5,
                  color: hasAverage
                      ? scheme.primary.withValues(alpha: 0.45)
                      : scheme.primary,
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
