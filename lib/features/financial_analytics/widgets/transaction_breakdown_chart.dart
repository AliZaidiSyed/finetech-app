import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/financial_analytics_model.dart';

import 'analytics_summary_card.dart';

class TransactionBreakdownChart extends StatelessWidget {
  final FinancialAnalyticsModel analytics;

  const TransactionBreakdownChart({super.key, required this.analytics});

  Widget _legend({
    required String label,
    required double percentage,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),

        const SizedBox(width: 8),

        Expanded(
          child: Text(
            label,

            style: const TextStyle(color: analyticsMuted, fontSize: 13),
          ),
        ),

        Text(
          '${percentage.toStringAsFixed(1)}%',

          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sections = <PieChartSectionData>[];

    void addSection(int amount, Color color) {
      if (amount <= 0) return;

      sections.add(
        PieChartSectionData(
          value: amount.toDouble(),

          color: color,

          radius: 23,

          showTitle: false,
        ),
      );
    }

    addSection(analytics.totalAdded, analyticsCyan);

    addSection(analytics.totalReceived, analyticsGreen);

    addSection(analytics.totalSent, analyticsRed);

    // Show a neutral ring when there are no transactions.
    if (sections.isEmpty) {
      sections.add(
        PieChartSectionData(
          value: 1,

          color: const Color(0xFF35385C),

          radius: 23,

          showTitle: false,
        ),
      );
    }

    final chart = SizedBox(
      width: 150,
      height: 150,

      child: Stack(
        alignment: Alignment.center,

        children: [
          PieChart(
            PieChartData(
              sections: sections,

              sectionsSpace: sections.length > 1 ? 3 : 0,

              centerSpaceRadius: 45,

              startDegreeOffset: -90,

              borderData: FlBorderData(show: false),
            ),
          ),

          Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              SizedBox(
                width: 78,

                child: FittedBox(
                  fit: BoxFit.scaleDown,

                  child: Text(
                    '${analytics.transactionCount}',

                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              const Text(
                'Transactions',

                style: TextStyle(color: analyticsMuted, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );

    final legends = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        _legend(
          label: 'Added',

          percentage: analytics.addedPercentage,

          color: analyticsCyan,
        ),

        const SizedBox(height: 14),

        _legend(
          label: 'Received',

          percentage: analytics.receivedPercentage,

          color: analyticsGreen,
        ),

        const SizedBox(height: 14),

        _legend(
          label: 'Sent',

          percentage: analytics.sentPercentage,

          color: analyticsRed,
        ),
      ],
    );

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
            'Transaction Breakdown',

            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 5),

          const Text(
            'Share of total transaction amount',

            style: TextStyle(color: analyticsMuted, fontSize: 12),
          ),

          const SizedBox(height: 20),

          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 280) {
                return Column(
                  children: [chart, const SizedBox(height: 20), legends],
                );
              }

              return Row(
                children: [
                  chart,

                  const SizedBox(width: 16),

                  Expanded(child: legends),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
