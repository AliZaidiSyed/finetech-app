import 'package:flutter/material.dart';

import '../models/financial_analytics_model.dart';

import 'analytics_summary_card.dart';

class AnalyticsPeriodFilter extends StatelessWidget {
  final AnalyticsPeriod selected;

  final ValueChanged<AnalyticsPeriod> onChanged;

  const AnalyticsPeriodFilter({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  String _label(AnalyticsPeriod period) {
    switch (period) {
      case AnalyticsPeriod.weekly:
        return 'Weekly';

      case AnalyticsPeriod.monthly:
        return 'Monthly';

      case AnalyticsPeriod.yearly:
        return 'Yearly';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: analyticsSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: AnalyticsPeriod.values.map((period) {
          final active = selected == period;

          return Expanded(
            child: Semantics(
              selected: active,
              button: true,
              child: Material(
                color: Colors.transparent,
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: active
                        ? const LinearGradient(
                            colors: [Color(0xFF3479FF), Color(0xFF7856E8)],
                          )
                        : null,

                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),

                    onTap: () => onChanged(period),

                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 13,
                      ),

                      child: Text(
                        _label(period),

                        textAlign: TextAlign.center,

                        style: TextStyle(
                          color: active ? Colors.white : analyticsMuted,

                          fontSize: 13,

                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
