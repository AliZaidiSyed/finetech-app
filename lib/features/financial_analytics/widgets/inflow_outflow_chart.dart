import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/financial_analytics_model.dart';

import 'analytics_summary_card.dart';

class InflowOutflowChart extends StatelessWidget {
  final List<AnalyticsChartItem> items;

  const InflowOutflowChart({super.key, required this.items});

  String _compactAmount(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}m';
    }

    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}k';
    }

    return value.toStringAsFixed(0);
  }

  double _maximum() {
    double highest = 0;

    for (final item in items) {
      highest = math.max(highest, item.inflow.toDouble());

      highest = math.max(highest, item.outflow.toDouble());
    }

    if (highest == 0) return 4;

    final step = math.max(1.0, (highest / 4).ceilToDouble());

    return step * 5;
  }

  Widget _legend(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),

        const SizedBox(width: 6),

        Text(
          label,
          style: const TextStyle(color: analyticsMuted, fontSize: 12),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final maximum = _maximum();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: analyticsSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Inflow vs Outflow',

            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 5),

          const Text(
            'Transaction amounts in PKR',

            style: TextStyle(color: analyticsMuted, fontSize: 12),
          ),

          const SizedBox(height: 24),

          LayoutBuilder(
            builder: (context, constraints) {
              // Keep yearly charts readable on narrow phones.
              final chartWidth = math.max(
                constraints.maxWidth,
                items.length * 42.0 + 46,
              );

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,

                child: SizedBox(
                  width: chartWidth,
                  height: 220,

                  child: BarChart(
                    BarChartData(
                      minY: 0,

                      maxY: maximum,

                      alignment: BarChartAlignment.spaceAround,

                      gridData: FlGridData(
                        show: true,

                        drawVerticalLine: false,

                        horizontalInterval: maximum / 5,

                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: Color(0xFF35385C),

                          strokeWidth: 1,

                          dashArray: [4, 4],
                        ),
                      ),

                      borderData: FlBorderData(show: false),

                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),

                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),

                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,

                            reservedSize: 44,

                            interval: maximum / 5,

                            getTitlesWidget: (value, meta) {
                              return Text(
                                _compactAmount(value),

                                style: const TextStyle(
                                  color: analyticsMuted,
                                  fontSize: 10,
                                ),
                              );
                            },
                          ),
                        ),

                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,

                            reservedSize: 30,

                            interval: 1,

                            getTitlesWidget: (value, meta) {
                              final index = value.toInt();

                              if (index < 0 ||
                                  index >= items.length ||
                                  value != index.toDouble()) {
                                return const SizedBox.shrink();
                              }

                              return Padding(
                                padding: const EdgeInsets.only(top: 10),

                                child: Text(
                                  items[index].label,

                                  style: const TextStyle(
                                    color: analyticsMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),

                      barTouchData: BarTouchData(
                        enabled: true,

                        touchTooltipData: BarTouchTooltipData(
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final label = rodIndex == 0 ? 'Inflow' : 'Outflow';

                            return BarTooltipItem(
                              '$label\n'
                              '${formatAnalyticsAmount(rod.toY.round())}',

                              const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          },
                        ),
                      ),

                      barGroups: List.generate(
                        items.length,

                        (index) => BarChartGroupData(
                          x: index,

                          barsSpace: 4,

                          barRods: [
                            BarChartRodData(
                              toY: items[index].inflow.toDouble(),

                              width: 12,

                              color: analyticsCyan,

                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),

                            BarChartRodData(
                              toY: items[index].outflow.toDouble(),

                              width: 12,

                              color: analyticsPurple,

                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 20),

          Center(
            child: Wrap(
              spacing: 24,
              runSpacing: 10,
              children: [
                _legend('Inflow', analyticsCyan),

                _legend('Outflow', analyticsPurple),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
