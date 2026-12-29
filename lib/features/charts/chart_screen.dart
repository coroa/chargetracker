import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/charge_dao.dart';
import '../../core/providers.dart';

const _axisWidth = 56.0;
const _barSlotWidth = 56.0;
const _labelHeight = 32.0;
const _hiddenTitles = AxisTitles(sideTitles: SideTitles(showTitles: false));

class ChartScreen extends ConsumerStatefulWidget {
  const ChartScreen({super.key});

  @override
  ConsumerState<ChartScreen> createState() => _ChartScreenState();
}

class _ChartScreenState extends ConsumerState<ChartScreen> {
  ChartPeriod _period = ChartPeriod.month;

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(chartDataProvider(_period));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Charts'),
        actions: [
          SegmentedButton<ChartPeriod>(
            segments: const [
              ButtonSegment(value: ChartPeriod.week, label: Text('Week')),
              ButtonSegment(value: ChartPeriod.month, label: Text('Month')),
            ],
            selected: {_period},
            onSelectionChanged: (s) => setState(() => _period = s.first),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: dataAsync.when(
        data: (points) => points.isEmpty
            ? const Center(child: Text('No data yet.'))
            : Padding(
                padding: const EdgeInsets.all(16),
                child: _buildChart(points),
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Widget _buildChart(List<ChartPoint> points) {
    final maxY = points.map((p) => p.totalKwh).reduce(max) * 1.2;

    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              key: ValueKey(_period),
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: SizedBox(
                width: max(constraints.maxWidth, points.length * _barSlotWidth),
                child: _buildBars(points, maxY),
              ),
            ),
          ),
        ),
        SizedBox(width: _axisWidth, child: _buildAxis(maxY)),
      ],
    );
  }

  Widget _buildAxis(double maxY) {
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: maxY,
        titlesData: FlTitlesData(
          rightTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) => Text(
                '${value.toInt()} kWh',
                style: const TextStyle(fontSize: 10),
              ),
              reservedSize: _axisWidth,
              maxIncluded: false,
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) => const SizedBox.shrink(),
              reservedSize: _labelHeight,
            ),
          ),
          leftTitles: _hiddenTitles,
          topTitles: _hiddenTitles,
        ),
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(show: false),
      ),
    );
  }

  Widget _buildBars(List<ChartPoint> points, double maxY) {
    final colors = Theme.of(context).colorScheme;
    final tooltipStyle = TextStyle(color: colors.onInverseSurface, fontSize: 14);

    return BarChart(
      BarChartData(
        minY: 0,
        maxY: maxY,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => colors.inverseSurface,
            getTooltipItem: (group, index, rod, rodIndex) =>
                BarTooltipItem('${points[index].label}\n${rod.toY.round()} kWh', tooltipStyle),
          ),
        ),
        barGroups: points.indexed
            .map((entry) => BarChartGroupData(
                  x: entry.$1,
                  barRods: [
                    BarChartRodData(
                      toY: entry.$2.totalKwh,
                      color: colors.primary,
                      width: 16,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ))
            .toList(),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i < 0 || i >= points.length) return const SizedBox.shrink();
                final label = points[i].label;
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(label,
                      style: const TextStyle(fontSize: 10),
                      overflow: TextOverflow.ellipsis),
                );
              },
              reservedSize: _labelHeight,
            ),
          ),
          rightTitles: _hiddenTitles,
          leftTitles: _hiddenTitles,
          topTitles: _hiddenTitles,
        ),
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(show: true),
      ),
    );
  }
}
