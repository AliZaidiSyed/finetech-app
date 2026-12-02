import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';

import '../../add_money/screens/add_money_screen.dart';

import '../../auth/bloc/auth_bloc.dart';
import '../../beneficiaries/screens/beneficiaries_screen.dart';
import '../../transfer/screens/send_money_screen.dart';
import '../../qr_payment/screens/qr_payment_screen.dart';
import '../../transactions/screens/transaction_history_screen.dart';
import '../../cards/screens/cards_screen.dart';

import '../../financial_analytics/screens/financial_analytics_screen.dart';

import '../../profile/screens/profile_screen.dart';

import '../cubit/dashboard_cubit.dart';

class QuickActions extends StatefulWidget {
  const QuickActions({super.key});

  @override
  State<QuickActions> createState() => _QuickActionsState();
}

class _QuickActionsState extends State<QuickActions> {
  bool _openingRoute = false;

  Future<void> _openPayment({required bool qr}) async {
    if (_openingRoute) return;

    _openingRoute = true;

    try {
      final dashboardCubit = context.read<DashboardCubit>();

      final uid = context.read<AuthBloc>().state.user?.uid ?? '';

      final balance = dashboardCubit.state.data?.balance ?? 0.0;

      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(
          builder: (_) => qr
              ? QrPaymentScreen(availableBalance: balance)
              : SendMoneyScreen(availableBalance: balance),
        ),
      );

      if (!mounted || dashboardCubit.isClosed) {
        return;
      }

      if (uid.isNotEmpty && context.read<AuthBloc>().state.user?.uid == uid) {
        await dashboardCubit.loadDashboard(uid);
      }
    } finally {
      _openingRoute = false;
    }
  }

  Future<void> _openBeneficiaries() async {
    if (_openingRoute) return;

    _openingRoute = true;

    try {
      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(builder: (_) => const BeneficiariesScreen()),
      );
    } finally {
      _openingRoute = false;
    }
  }

  Future<void> _openHistory() async {
    if (_openingRoute) return;

    final userId = context.read<AuthBloc>().state.user?.uid ?? '';

    if (userId.isEmpty) {
      _showLoginMessage();
      return;
    }

    _openingRoute = true;

    try {
      final dashboardCubit = context.read<DashboardCubit>();

      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(
          builder: (_) => TransactionHistoryScreen(userId: userId),
        ),
      );

      if (!mounted || dashboardCubit.isClosed) {
        return;
      }

      if (context.read<AuthBloc>().state.user?.uid == userId) {
        await dashboardCubit.loadDashboard(userId);
      }
    } finally {
      _openingRoute = false;
    }
  }

  Future<void> _openAddMoney() async {
    if (_openingRoute) return;

    final userId = context.read<AuthBloc>().state.user?.uid ?? '';

    if (userId.isEmpty) {
      _showLoginMessage();
      return;
    }

    final dashboardCubit = context.read<DashboardCubit>();

    final isBalanceVisible = dashboardCubit.state.isBalanceVisible;

    _openingRoute = true;

    try {
      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(
          builder: (_) => AddMoneyScreen(
            userId: userId,
            isBalanceVisible: isBalanceVisible,
          ),
        ),
      );

      if (!mounted || dashboardCubit.isClosed) {
        return;
      }

      if (context.read<AuthBloc>().state.user?.uid == userId) {
        await dashboardCubit.loadDashboard(userId);
      }
    } finally {
      _openingRoute = false;
    }
  }

  Future<void> _openVirtualCards() async {
    if (_openingRoute) return;

    final userId = context.read<AuthBloc>().state.user?.uid ?? '';

    if (userId.isEmpty) {
      _showLoginMessage();
      return;
    }

    _openingRoute = true;

    try {
      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(builder: (_) => CardsScreen(userId: userId)),
      );
    } finally {
      _openingRoute = false;
    }
  }

  Future<void> _openFinancialAnalytics() async {
    if (_openingRoute) return;

    final userId = context.read<AuthBloc>().state.user?.uid ?? '';

    if (userId.isEmpty) {
      _showLoginMessage();
      return;
    }

    _openingRoute = true;

    try {
      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(
          builder: (_) => FinancialAnalyticsScreen(userId: userId),
        ),
      );
    } finally {
      _openingRoute = false;
    }
  }

  Future<void> _openProfile() async {
    if (_openingRoute) return;

    final userId = context.read<AuthBloc>().state.user?.uid ?? '';

    if (userId.isEmpty) {
      _showLoginMessage();
      return;
    }

    _openingRoute = true;

    try {
      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(builder: (_) => ProfileScreen(userId: userId)),
      );
    } finally {
      _openingRoute = false;
    }
  }

  void _showLoginMessage() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Please login again.')));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
            final columns = constraints.maxWidth >= 320 * scale ? 4 : 2;
            final width = constraints.maxWidth / columns;
            return Wrap(
              runSpacing: 16,
              children: [
                _QuickActionItem(
                  title: 'Transfer',
                  icon: Icons.send_rounded,
                  onTap: () => _openPayment(qr: false),
                ),

                _QuickActionItem(
                  title: 'Payees',
                  icon: Icons.people_alt_outlined,
                  onTap: _openBeneficiaries,
                ),

                _QuickActionItem(
                  title: 'QR Pay',
                  icon: Icons.qr_code_scanner_rounded,
                  onTap: () => _openPayment(qr: true),
                ),

                _QuickActionItem(
                  title: 'History',
                  icon: Icons.history_rounded,
                  onTap: _openHistory,
                ),
              ].map((item) => SizedBox(width: width, child: item)).toList(),
            );
          },
        ),

        const SizedBox(height: 22),

        _buildFeatureTile(
          title: 'Add Money',
          subtitle: 'Add funds to your account',
          icon: Icons.add_card_rounded,
          onTap: _openAddMoney,
        ),

        const SizedBox(height: 12),

        _buildFeatureTile(
          title: 'Virtual Debit Card',
          subtitle: 'Create and manage your virtual card',
          icon: Icons.credit_card_rounded,
          onTap: _openVirtualCards,
        ),

        const SizedBox(height: 12),

        _buildFeatureTile(
          title: 'Financial Analytics',

          subtitle: 'Track your financial activity',

          icon: Icons.insights_rounded,

          onTap: _openFinancialAnalytics,
        ),

        const SizedBox(height: 12),

        _buildFeatureTile(
          title: 'My Profile',
          subtitle: 'View and manage your profile',
          icon: Icons.person_outline_rounded,
          onTap: _openProfile,
        ),
      ],
    );
  }

  Widget _buildFeatureTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.cyan.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.cyan, size: 24),
        ),
        title: Text(
          title,

          style: const TextStyle(
            color: AppColors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,

          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios_rounded,
          color: AppColors.textSecondary,
          size: 16,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _QuickActionItem extends StatelessWidget {
  final String title;

  final IconData icon;

  final VoidCallback onTap;

  const _QuickActionItem({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Column(
          children: [
            Container(
              height: 58,
              width: 58,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.cyan.withValues(alpha: 0.24),
                ),
              ),
              child: Icon(icon, color: AppColors.cyan, size: 26),
            ),

            const SizedBox(height: 10),

            Text(
              title,

              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.white, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
