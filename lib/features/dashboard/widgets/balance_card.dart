import 'package:finetech_app/core/utils/formatters.dart';

import 'package:finetech_app/core/theme/app_colors.dart';
import 'package:finetech_app/core/theme/app_gradients.dart';
import 'package:flutter/material.dart';

class BalanceCard extends StatelessWidget {
  final double balance;
  final String currency;
  final String accountNumber;
  final bool isBalanceVisible;
  final VoidCallback onVisibilityPressed;
  const BalanceCard({
    super.key,
    required this.balance,
    required this.currency,
    required this.accountNumber,
    required this.isBalanceVisible,
    required this.onVisibilityPressed,
  });

  @override
  Widget build(BuildContext context) {
    final formattedBalance = AppFormatters.amount(balance);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: AppGradients.balanceCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: AppColors.purple.withValues(alpha: 0.20),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  "Available Virtual Balance",
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
              ),

              IconButton(
                tooltip: isBalanceVisible ? "Hide balance" : "Show balance",
                onPressed: onVisibilityPressed,
                icon: Icon(
                  isBalanceVisible
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: AppColors.white,
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              isBalanceVisible
                  ? "$currency $formattedBalance"
                  : "$currency ••••••••",
              style: TextStyle(
                color: AppColors.white,
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  accountNumber == '0000' || accountNumber.isEmpty
                      ? 'View Account Details'
                      : 'Account •••• ${accountNumber.length > 4 ? accountNumber.substring(accountNumber.length - 4) : accountNumber}',
                  style: TextStyle(color: AppColors.white, fontSize: 13),
                ),
              ),

              Icon(Icons.account_balance_rounded, color: AppColors.cyan),
            ],
          ),
          SizedBox(height: 8),
          Text(
            "Digital Wallet",
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10,
              letterSpacing: 2,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
