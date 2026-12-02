import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:finetech_app/features/accounts/screens/account_details_screen.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';

import '../../transaction_pin/repository/pin_repository.dart';
import '../../transaction_pin/screens/create_pin_screen.dart';
import '../../transaction_pin/screens/change_pin_screen.dart';

import '../../transaction_pin/screens/forget_pin_screen.dart';

import '../../transactions/screens/transaction_history_screen.dart';

import '../cubit/dashboard_cubit.dart';
import '../cubit/dashboard_state.dart';

import '../widgets/balance_card.dart';
import '../widgets/quick_actions.dart';
import '../widgets/recent_transactions.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = context.select(
      (AuthBloc bloc) => bloc.state.user?.uid ?? '',
    );

    if (userId.isEmpty) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Text(
            'Please login again.',

            style: TextStyle(color: AppColors.white),
          ),
        ),
      );
    }

    return BlocProvider<DashboardCubit>(
      key: ValueKey(userId),
      create: (_) => getIt<DashboardCubit>()..loadDashboard(userId),
      child: DashboardView(userId: userId),
    );
  }
}

class DashboardView extends StatefulWidget {
  final String userId;

  const DashboardView({super.key, required this.userId});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  bool _openingPinSettings = false;

  bool _openingHistory = false;

  Future<void> _openTransactionPin() async {
    if (_openingPinSettings || _openingHistory) {
      return;
    }

    setState(() {
      _openingPinSettings = true;
    });

    try {
      final repository = getIt<PinRepository>();

      final status = await repository.getPinStatus();

      if (!mounted) return;

      final currentUserId = context.read<AuthBloc>().state.user?.uid;

      if (currentUserId != widget.userId) {
        return;
      }

      final Widget destination;

      if (!status.hasPin) {
        destination = const CreatePinScreen();
      } else if (status.isLocked) {
        destination = const ForgotPinScreen();

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Your transaction PIN is locked. '
                'Verify your identity to reset it.',
              ),
            ),
          );
      } else {
        destination = const ChangePinScreen();
      }

      await Navigator.push<bool>(
        context,

        MaterialPageRoute<bool>(builder: (_) => destination),
      );
    } on PinException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to load PIN settings.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _openingPinSettings = false;
        });
      }
    }
  }

  Future<void> _openAccountDetails(BuildContext context) async {
    final dashboardCubit = context.read<DashboardCubit>();

    await Navigator.push(
      context,

      MaterialPageRoute(builder: (_) => AccountDetailsScreen()),
    );

    if (!mounted || !context.mounted || dashboardCubit.isClosed) {
      return;
    }

    if (context.read<AuthBloc>().state.user?.uid == widget.userId) {
      await dashboardCubit.loadDashboard(widget.userId);
    }
  }

  Future<void> _openTransactionHistory() async {
    if (_openingHistory || _openingPinSettings) {
      return;
    }

    if (context.read<AuthBloc>().state.user?.uid != widget.userId) {
      return;
    }

    setState(() {
      _openingHistory = true;
    });

    final dashboardCubit = context.read<DashboardCubit>();

    try {
      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(
          builder: (_) => TransactionHistoryScreen(userId: widget.userId),
        ),
      );

      if (!mounted || dashboardCubit.isClosed) {
        return;
      }

      if (context.read<AuthBloc>().state.user?.uid == widget.userId) {
        await dashboardCubit.loadDashboard(widget.userId);
      }
    } finally {
      if (mounted) {
        setState(() {
          _openingHistory = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = widget.userId;

    final email = context.read<AuthBloc>().state.user?.email ?? '';

    final displayName = email.isEmpty
        ? 'Account Holder'
        : email.split('@').first;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: Center(
          child: SizedBox(
            width: 880,
            height: double.infinity,
            child: SafeArea(
              child: RefreshIndicator(
                color: AppColors.cyan,
                onRefresh: () {
                  return context.read<DashboardCubit>().loadDashboard(userId);
                },
                child: BlocBuilder<DashboardCubit, DashboardState>(
                  builder: (context, state) {
                    final data = state.data;

                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      children: [
                        Row(
                          children: [
                            Container(
                              height: 48,
                              width: 48,
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(
                                Icons.account_balance_wallet_rounded,

                                color: AppColors.cyan,
                              ),
                            ),

                            const SizedBox(width: 12),

                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Welcome back',

                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),

                                  const SizedBox(height: 4),

                                  Text(
                                    displayName,

                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            IconButton(
                              tooltip: 'Logout',
                              icon: const Icon(
                                Icons.logout_rounded,

                                color: AppColors.white,
                              ),
                              onPressed: () {
                                context.read<AuthBloc>().add(
                                  const LogOutRequested(),
                                );
                              },
                            ),
                          ],
                        ),

                        const SizedBox(height: 30),

                        if ((state.status == DashboardStatus.loading ||
                                state.status == DashboardStatus.initial) &&
                            data == null)
                          const Padding(
                            padding: EdgeInsets.only(top: 90),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColors.cyan,
                              ),
                            ),
                          )
                        else if (state.status == DashboardStatus.failure &&
                            data == null)
                          Column(
                            children: [
                              const SizedBox(height: 70),

                              const Icon(
                                Icons.error_outline,

                                color: AppColors.cyan,
                                size: 48,
                              ),

                              const SizedBox(height: 16),

                              Text(
                                state.errorMessage ??
                                    'Unable to load dashboard.',

                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.white),
                              ),

                              const SizedBox(height: 16),

                              ElevatedButton(
                                onPressed: () {
                                  context.read<DashboardCubit>().loadDashboard(
                                    userId,
                                  );
                                },
                                child: const Text('Retry'),
                              ),
                            ],
                          )
                        else if (data != null) ...[
                          if (state.status == DashboardStatus.loading)
                            const LinearProgressIndicator(
                              color: AppColors.cyan,
                            ),

                          if (state.status == DashboardStatus.failure)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                '${state.errorMessage ?? 'Could not refresh data.'} '
                                'Showing previously loaded data.',

                                style: const TextStyle(
                                  color: AppColors.warning,
                                  fontSize: 12,
                                ),
                              ),
                            ),

                          const Text(
                            'My Account',

                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 16),

                          GestureDetector(
                            onTap: () => _openAccountDetails(context),
                            child: BalanceCard(
                              balance: data.balance,
                              currency: data.currency,
                              accountNumber: data.accountNumber,
                              isBalanceVisible: state.isBalanceVisible,
                              onVisibilityPressed: () {
                                context
                                    .read<DashboardCubit>()
                                    .toggleBalanceVisibility();
                              },
                            ),
                          ),

                          const SizedBox(height: 30),

                          const Text(
                            'Quick Actions',

                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 18),

                          const QuickActions(),

                          const SizedBox(height: 24),

                          Material(
                            color: Colors.white.withValues(alpha: 0.05),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.10),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              enabled: !_openingPinSettings && !_openingHistory,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFF302354),
                                child: Icon(
                                  Icons.shield_outlined,

                                  color: Color(0xFFBBA1FF),
                                ),
                              ),
                              title: const Text(
                                'Transaction PIN',

                                style: TextStyle(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              subtitle: const Text(
                                'Manage or recover your transaction PIN',

                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: _openingPinSettings
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.cyan,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.arrow_forward_ios_rounded,

                                      color: AppColors.textSecondary,
                                      size: 16,
                                    ),

                              onTap: _openingPinSettings || _openingHistory
                                  ? null
                                  : _openTransactionPin,
                            ),
                          ),

                          const SizedBox(height: 32),

                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Recent Transactions',

                                  style: TextStyle(
                                    color: AppColors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),

                              TextButton(
                                onPressed:
                                    _openingHistory || _openingPinSettings
                                    ? null
                                    : _openTransactionHistory,

                                child: const Text(
                                  'See All',

                                  style: TextStyle(color: AppColors.cyan),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          if (data.recentTransactionsError != null)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.glassBorder,
                                ),
                              ),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,

                                    color: AppColors.warning,
                                    size: 26,
                                  ),

                                  const SizedBox(height: 10),

                                  Text(
                                    data.recentTransactionsError!,

                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),

                                  TextButton(
                                    onPressed:
                                        state.status == DashboardStatus.loading
                                        ? null
                                        : () {
                                            context
                                                .read<DashboardCubit>()
                                                .loadDashboard(userId);
                                          },

                                    child: const Text(
                                      'Retry',

                                      style: TextStyle(color: AppColors.cyan),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            RecentTransactions(
                              transactions: data.recentTransactions,
                            ),

                          const SizedBox(height: 24),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
