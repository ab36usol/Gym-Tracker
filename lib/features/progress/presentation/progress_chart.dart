import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:gym_tracker/core/utils/formatters.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:gym_tracker/domain/exercises/tracking.dart';
import 'package:gym_tracker/widgets/chart_style.dart';
import 'package:material_ui/material_ui.dart';

/// Value of [metric] for headlines and tooltips: "82,5 kg", "1.250 kg",
/// "0:45 min", "5,2 km".
String formatProgressValue(ProgressMetric metric, double v) =>
    switch (metric.unit) {
      ProgressUnit.kg =>
        metric == ProgressMetric.volume
            ? formatVolume(v)
            : formatCalculatedWeight(v),
      ProgressUnit.seconds => formatSetDuration(v.round()),
      ProgressUnit.meters => formatDistance(v.round()),
    };

/// Short axis label of [metric]: kg as plain number, time "0:45",
/// distance in km "5,2".
String _axisLabel(ProgressMetric metric, double v) => switch (metric.unit) {
  ProgressUnit.kg => formatNumber(v, decimals: 0),
  ProgressUnit.seconds => formatDurationInput(v.round()),
  ProgressUnit.meters => formatNumber(v / 1000),
};

/// Weekly line chart of one metric. New records are drawn as larger, amber
/// dots. Gets at most a few hundred points (one per week).
class ProgressChart extends StatelessWidget {
  const ProgressChart({required this.points, required this.metric, super.key});

  final List<ChartPoint> points;
  final ProgressMetric metric;

  String _value(double v) => formatProgressValue(metric, v);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final record = Colors.amber.shade700;

    final ys = points.map((p) => p.y);
    final minY = ys.reduce(math.min);
    final maxY = ys.reduce(math.max);
    // Some headroom.
    final span = math.max(maxY - minY, maxY * 0.1);
    // Sums start at 0, best values a bit below the minimum.
    final fromZero =
        metric == ProgressMetric.volume ||
        metric == ProgressMetric.totalDuration ||
        metric == ProgressMetric.totalDistance;
    final lower = fromZero ? 0.0 : math.max(0, minY - span * 0.25).toDouble();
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
          gridData: chartGrid(scheme),
          borderData: FlBorderData(show: false),
          titlesData: chartTitles(
            theme,
            leftReservedSize: 44,
            leftLabel: (v) => _axisLabel(metric, v),
            maxX: maxX,
            xInterval: xInterval,
            dateAt: (x) {
              final first = points.first.weekStart;
              return DateTime(
                first.year,
                first.month,
                first.day + (x * 7).round(),
              );
            },
          ),
          lineTouchData: chartTouch(
            scheme,
            (spots) => [
              for (final s in spots)
                chartTooltip(
                  theme,
                  '${formatWeekOfYear(points[s.spotIndex].weekStart)} · '
                  'ab ${formatShortDate(points[s.spotIndex].weekStart)}',
                  _value(s.y),
                  extra: [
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
