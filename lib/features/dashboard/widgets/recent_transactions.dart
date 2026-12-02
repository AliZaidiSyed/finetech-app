import 'package:finetech_app/shared/widgets/empty_state_widget.dart';
import 'package:finetech_app/core/utils/formatters.dart';

import 'package:finetech_app/core/theme/app_colors.dart';
import 'package:finetech_app/features/dashboard/models/dashboard_data.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class RecentTransactions extends StatelessWidget {
  final List<DashboardTransaction> transactions;
  const RecentTransactions({super.key, required this.transactions});

  @override
  Widget build(BuildContext context) {
    if (transactions.isEmpty) {
      return const EmptyStateWidget(message: 'No transactions yet');
    }

    return Column(
      children: transactions.map((transaction) {
        final amount = AppFormatters.amount(transaction.amount);

        final date = DateFormat('dd MMM yyyy').format(transaction.date);

        return Container(
          margin: EdgeInsets.only(bottom: 12),
          padding: EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: AppColors.purple.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  transaction.isCredit
                      ? Icons.south_west_rounded
                      : Icons.north_east_rounded,

                  color: transaction.isCredit
                      ? AppColors.cyan
                      : AppColors.white,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaction.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      date,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(width: 8),

              Text(
                '${transaction.isCredit ? '+' : '-'} '
                'PKR $amount',
                style: TextStyle(
                  color: transaction.isCredit
                      ? AppColors.cyan
                      : AppColors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
