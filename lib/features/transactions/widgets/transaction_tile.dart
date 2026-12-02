import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';

import '../models/transaction_model.dart';

class TransactionTile extends StatelessWidget {
  final TransactionModel transaction;

  final VoidCallback? onTap;

  const TransactionTile({super.key, required this.transaction, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isCredit = transaction.isCredit;

    final amountColor = isCredit ? AppColors.success : AppColors.white;

    final iconColor = isCredit ? AppColors.success : AppColors.cyan;

    final formattedAmount = NumberFormat.decimalPattern('en_US')
        .format(transaction.amount);

    final formattedDate = DateFormat(
      'dd MMM yyyy, hh:mm a',
      'en_US',
    ).format(transaction.createdAt.toLocal());

    final statusColor = transaction.isCompleted
        ? AppColors.success
        : AppColors.warning;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.glassBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        isCredit
                            ? Icons.south_west_rounded
                            : Icons.north_east_rounded,

                        color: iconColor,
                        size: 25,
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            transaction.title,

                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),

                          const SizedBox(height: 5),

                          Text(
                            formattedDate,

                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),

                    Flexible(
                      child: Text(
                        '${isCredit ? '+' : '-'} '
                        '${transaction.currency} '
                        '$formattedAmount',

                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: amountColor,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                const Divider(color: AppColors.glassBorder, height: 1),

                const SizedBox(height: 12),

                Row(
                  children: [
                    Icon(
                      transaction.isTopUp
                          ? Icons.account_balance_wallet_outlined
                          : transaction.isQrPayment
                          ? Icons.qr_code_rounded
                          : Icons.account_balance_outlined,

                      color: AppColors.textSecondary,
                      size: 15,
                    ),

                    const SizedBox(width: 6),

                    Expanded(
                      child: Text(
                        transaction.paymentMethod,

                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        transaction.isCompleted
                            ? 'Completed'
                            : transaction.status,

                        style: TextStyle(
                          color: statusColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Ref: ${transaction.transferId}',

                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ),

                    if (onTap != null) ...[
                      const SizedBox(width: 8),

                      const Icon(
                        Icons.arrow_forward_ios_rounded,

                        color: AppColors.cyan,
                        size: 12,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
