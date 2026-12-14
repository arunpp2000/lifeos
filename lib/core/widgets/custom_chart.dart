import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';

typedef ValueLabel = String Function(double value);

String _defaultLabel(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

/// Picks a label step so at most ~8 x-axis labels are shown.
int _labelStep(int count) => count <= 8 ? 1 : (count / 7).ceil();

FlTitlesData _titles(BuildContext context, List<String> labels) {
  final step = _labelStep(labels.length);
  final style = context.textTheme.labelSmall?.copyWith(color: context.palette.textTertiary);
  return FlTitlesData(
    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 26,
        interval: 1,
        getTitlesWidget: (value, meta) {
          final i = value.round();
          if (i < 0 || i >= labels.length || value != i.toDouble() || i % step != 0) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(labels[i], style: style),
          );
        },
      ),
    ),
  );
}

FlGridData _grid(BuildContext context, double maxY) => FlGridData(
      show: true,
      drawVerticalLine: false,
      horizontalInterval: maxY / 4,
      getDrawingHorizontalLine: (_) => FlLine(
        color: context.palette.border,
        strokeWidth: 1,
        dashArray: const [4, 4],
      ),
    );

class CustomBarChart extends StatelessWidget {
  const CustomBarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.color,
    this.height = 170,
    this.valueLabel = _defaultLabel,
    this.highlightIndex,
    this.maxY,
  });

  final List<double> values;
  final List<String> labels;
  final Color color;
  final double height;
  final ValueLabel valueLabel;
  final int? highlightIndex;
  final double? maxY;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final peak = values.fold<double>(0, math.max);
    final top = maxY ?? (peak <= 0 ? 1.0 : peak * 1.2);
    final barWidth = values.length > 14 ? 6.0 : (values.length > 7 ? 10.0 : 18.0);
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: top,
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          gridData: _grid(context, top),
          borderData: FlBorderData(show: false),
          titlesData: _titles(context, labels),
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => p.surfaceAlt,
              getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                valueLabel(rod.toY),
                TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 12),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < values.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: values[i],
                    width: barWidth,
                    color: highlightIndex == null || highlightIndex == i
                        ? color
                        : color.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(barWidth / 2.5)),
                    backDrawRodData: BackgroundBarChartRodData(
                      show: true,
                      toY: top,
                      color: p.surfaceAlt.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
          ],
        ),
        duration: Motion.medium,
      ),
    );
  }
}

class CustomLineChart extends StatelessWidget {
  const CustomLineChart({
    super.key,
    required this.values,
    required this.labels,
    required this.color,
    this.height = 170,
    this.maxY,
    this.valueLabel = _defaultLabel,
  });

  final List<double> values;
  final List<String> labels;
  final Color color;
  final double height;
  final double? maxY;
  final ValueLabel valueLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final peak = values.fold<double>(0, math.max);
    final top = maxY ?? (peak <= 0 ? 1.0 : peak * 1.2);
    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: top,
          minX: 0,
          maxX: math.max(0, values.length - 1).toDouble(),
          gridData: _grid(context, top),
          borderData: FlBorderData(show: false),
          titlesData: _titles(context, labels),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => p.surfaceAlt,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    valueLabel(s.y),
                    TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i])],
              isCurved: true,
              curveSmoothness: 0.3,
              preventCurveOverShooting: true,
              color: color,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(show: values.length <= 7),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0.0)],
                ),
              ),
            ),
          ],
        ),
        duration: Motion.medium,
      ),
    );
  }
}

class PieSegment {
  const PieSegment({required this.label, required this.value, required this.color});

  final String label;
  final double value;
  final Color color;
}

class CustomPieChart extends StatelessWidget {
  const CustomPieChart({
    super.key,
    required this.segments,
    this.size = 160,
    this.centerTitle,
    this.centerSubtitle,
  });

  final List<PieSegment> segments;
  final double size;
  final String? centerTitle;
  final String? centerSubtitle;

  @override
  Widget build(BuildContext context) {
    final hasData = segments.any((s) => s.value > 0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              sectionsSpace: hasData ? 2 : 0,
              centerSpaceRadius: size * 0.33,
              startDegreeOffset: -90,
              sections: hasData
                  ? [
                      for (final s in segments.where((s) => s.value > 0))
                        PieChartSectionData(
                          value: s.value,
                          color: s.color,
                          radius: size * 0.14,
                          showTitle: false,
                        ),
                    ]
                  : [
                      PieChartSectionData(
                        value: 1,
                        color: context.palette.surfaceAlt,
                        radius: size * 0.14,
                        showTitle: false,
                      ),
                    ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (centerTitle != null)
                Text(centerTitle!, style: context.textTheme.titleMedium),
              if (centerSubtitle != null)
                Text(centerSubtitle!, style: context.textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

class ChartLegendItem extends StatelessWidget {
  const ChartLegendItem({super.key, required this.color, required this.label, this.value});

  final Color color;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
          ),
          gap8,
          Expanded(child: Text(label, style: context.textTheme.bodyMedium, overflow: TextOverflow.ellipsis)),
          if (value != null) Text(value!, style: context.textTheme.labelLarge),
        ],
      ),
    );
  }
}
