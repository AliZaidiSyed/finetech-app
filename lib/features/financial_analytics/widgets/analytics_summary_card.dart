import 'package:flutter/material.dart';

const analyticsSurface = Color(0xFF171A42);
const analyticsCyan = Color(0xFF26C9ED);
const analyticsGreen = Color(0xFF34D399);
const analyticsRed = Color(0xFFFB7185);
const analyticsPurple = Color(0xFFA78BFA);
const analyticsMuted = Color(0xFFBCC5F0);

// Format amounts without an additional package.
String formatAnalyticsAmount(int amount) {
  final formatted = amount.abs().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  return '${amount < 0 ? '-' : ''}PKR $formatted';
}

class AnalyticsSummaryCard extends StatelessWidget {
  final String title;
  final int amount;
  final IconData icon;
  final Color color;
  final bool hidden;

  const AnalyticsSummaryCard({
    super.key,
    required this.title,
    required this.amount,
    required this.icon,
    required this.color,
    this.hidden = false,
  });

  @override
  Widget build(BuildContext context) {
    final displayColor = hidden ? analyticsMuted : color;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: analyticsSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: displayColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: displayColor, size: 22),
          ),

          const SizedBox(height: 14),

          Text(
            title,
            style: const TextStyle(color: analyticsMuted, fontSize: 12),
          ),

          const SizedBox(height: 8),

          Text(
            hidden ? 'PKR ••••••' : formatAnalyticsAmount(amount),
            semanticsLabel: hidden ? 'Amount hidden' : null,
            style: TextStyle(
              color: displayColor,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
