import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

enum TransactionDirectionFilter { all, received, sent }

enum TransactionPaymentFilter { all, bankTransfer, qrPayment, topUp }

class TransactionFilter extends StatelessWidget {
  final TransactionDirectionFilter direction;
  final TransactionPaymentFilter payment;

  final ValueChanged<TransactionDirectionFilter> onDirectionChanged;

  final ValueChanged<TransactionPaymentFilter> onPaymentChanged;

  const TransactionFilter({
    super.key,
    required this.direction,
    required this.payment,
    required this.onDirectionChanged,
    required this.onPaymentChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Transaction Type',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 8),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _filterChip(
              label: 'All',
              selected: direction == TransactionDirectionFilter.all,
              onTap: () => onDirectionChanged(TransactionDirectionFilter.all),
            ),

            _filterChip(
              label: 'Received',
              selected: direction == TransactionDirectionFilter.received,
              onTap: () =>
                  onDirectionChanged(TransactionDirectionFilter.received),
            ),

            _filterChip(
              label: 'Sent',
              selected: direction == TransactionDirectionFilter.sent,
              onTap: () => onDirectionChanged(TransactionDirectionFilter.sent),
            ),
          ],
        ),

        const SizedBox(height: 16),

        const Text(
          'Payment Method',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 8),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _filterChip(
              label: 'All Methods',
              selected: payment == TransactionPaymentFilter.all,
              onTap: () => onPaymentChanged(TransactionPaymentFilter.all),
            ),

            _filterChip(
              label: 'Transfer',
              selected: payment == TransactionPaymentFilter.bankTransfer,
              onTap: () =>
                  onPaymentChanged(TransactionPaymentFilter.bankTransfer),
            ),

            _filterChip(
              label: 'QR Payment',
              selected: payment == TransactionPaymentFilter.qrPayment,
              onTap: () => onPaymentChanged(TransactionPaymentFilter.qrPayment),
            ),

            _filterChip(
              label: 'Add Money',
              selected: payment == TransactionPaymentFilter.topUp,
              onTap: () => onPaymentChanged(TransactionPaymentFilter.topUp),
            ),
          ],
        ),
      ],
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.cyan.withValues(alpha: 0.16),
      labelStyle: TextStyle(
        color: selected ? AppColors.cyan : AppColors.textSecondary,
        fontSize: 12,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
      side: BorderSide(
        color: selected ? AppColors.cyan : AppColors.glassBorder,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}
