import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:intl/intl.dart';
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

  static final DateFormat _axisDate = DateFormat('dd.MM.', 'de_DE');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final labelStyle = theme.textTheme.labelSmall!.copyWith(
      color: scheme.onSurfaceVariant,
    );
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
                reservedSize: 40,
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
                  final day = DateTime(
                    first.year,
                    first.month,
                    first.day + value.round(),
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
                  // Only the measurement line gets a tooltip.
                  s.barIndex == (hasAverage ? 1 : 0)
                      ? LineTooltipItem(
                          '${formatShortDate(series[s.spotIndex].date)}\n',
                          theme.textTheme.labelSmall!.copyWith(
                            color: scheme.onInverseSurface,
                          ),
                          children: [
                            TextSpan(
                              text: formatBodyValue(s.y, metric.unit),
                              style: theme.textTheme.labelLarge!.copyWith(
                                color: scheme.onInverseSurface,
                              ),
                            ),
                          ],
                        )
                      : null,
              ],
            ),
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
