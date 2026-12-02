import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';
import '../../../core/utils/formatters.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../profile/cubit/profile_cubit.dart';
import '../../profile/cubit/profile_state.dart';
import '../../qr_payment/cubit/qr_payment_cubit.dart';
import '../../qr_payment/cubit/qr_payment_state.dart';
import '../../qr_payment/screens/my_qr_screen.dart';
import '../cubit/account_cubit.dart';
import '../cubit/account_state.dart';

class AccountDetailsScreen extends StatelessWidget {
  const AccountDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthBloc>().state.user?.uid ?? '';

    return MultiBlocProvider(
      key: ValueKey(uid),
      providers: [
        BlocProvider<AccountCubit>(
          create: (_) => getIt<AccountCubit>()..loadAccount(uid),
        ),
        BlocProvider<ProfileCubit>(
          create: (_) => getIt<ProfileCubit>()..loadProfile(uid),
        ),
        BlocProvider<QrPaymentCubit>(
          create: (_) => getIt<QrPaymentCubit>()..loadMyQrCode(uid),
        ),
      ],
      child: _AccountDetailsView(userId: uid),
    );
  }
}

class _AccountDetailsView extends StatelessWidget {
  final String userId;

  const _AccountDetailsView({required this.userId});

  bool _ownsSession(BuildContext context) =>
      userId.isNotEmpty &&
      context.read<AuthBloc>().state.user?.uid == userId &&
      getIt<FirebaseAuth>().currentUser?.uid == userId;

  Future<void> _copyAccountNumber(BuildContext context, String number) async {
    if (!_ownsSession(context)) return;
    try {
      await Clipboard.setData(ClipboardData(text: number));
      if (!context.mounted || !_ownsSession(context)) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Account number copied.')));
    } catch (_) {
      if (!context.mounted || !_ownsSession(context)) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to copy account number.')),
      );
    }
  }

  Future<void> _refresh(BuildContext context) async {
    final accountCubit = context.read<AccountCubit>();
    final profileCubit = context.read<ProfileCubit>();
    final qrCubit = context.read<QrPaymentCubit>();

    await accountCubit.loadAccount(userId);
    if (!context.mounted || !_ownsSession(context)) return;
    if (accountCubit.state.status != AccountStatus.success) return;

    await Future.wait<void>([
      profileCubit.loadProfile(userId),
      qrCubit.loadMyQrCode(userId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthBloc>().state.user;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Account Details')),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: Center(
          child: SizedBox(
            width: 720,
            height: double.infinity,
            child: SafeArea(
              child: user?.uid != userId || !_ownsSession(context)
                  ? const Center(child: Text('Please login again.'))
                  : BlocBuilder<AccountCubit, AccountState>(
                      builder: (context, state) {
                        if (state.status == AccountStatus.initial ||
                            state.status == AccountStatus.loading) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.cyan,
                            ),
                          );
                        }

                        final account = state.account;
                        if (state.status == AccountStatus.failure ||
                            account == null) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    state.errorMessage ??
                                        'Account unavailable.',
                                    style: const TextStyle(
                                      color: AppColors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  ElevatedButton(
                                    onPressed: () => context
                                        .read<AccountCubit>()
                                        .loadAccount(userId),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final createdDate = account.createdAt == null
                            ? 'Not available'
                            : DateFormat('dd MMM yyyy')
                                  .format(account.createdAt!.toLocal());

                        return RefreshIndicator(
                          onRefresh: () => _refresh(context),
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(24),
                            children: [
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  gradient: AppGradients.balanceCard,
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.account_balance_rounded,
                                      color: AppColors.cyan,
                                      size: 40,
                                    ),
                                    const SizedBox(height: 20),
                                    const Text(
                                      'Available Virtual Balance',
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        '${account.currency} ${AppFormatters.amount(account.balance)}',
                                        style: const TextStyle(
                                          color: AppColors.white,
                                          fontSize: 28,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              BlocBuilder<ProfileCubit, ProfileState>(
                                builder: (context, profileState) {
                                  final profile = profileState.profile;
                                  return _DetailTile(
                                    icon: Icons.person_outline_rounded,
                                    label: 'Account Holder',
                                    value:
                                        profile?.displayName ??
                                        (profileState.isLoading
                                            ? 'Loading...'
                                            : 'Unavailable'),
                                    trailing:
                                        profileState.status ==
                                            ProfileStatus.failure
                                        ? IconButton(
                                            tooltip: 'Retry profile',
                                            onPressed: () => context
                                                .read<ProfileCubit>()
                                                .loadProfile(userId),
                                            icon: const Icon(
                                              Icons.refresh,
                                              color: AppColors.cyan,
                                            ),
                                          )
                                        : null,
                                  );
                                },
                              ),
                              BlocBuilder<QrPaymentCubit, QrPaymentState>(
                                builder: (context, qrState) {
                                  final number =
                                      qrState.qrPayment?.transferCode;
                                  final loading =
                                      qrState.status ==
                                          QrPaymentStatus.initial ||
                                      qrState.status == QrPaymentStatus.loading;
                                  return Column(
                                    children: [
                                      _DetailTile(
                                        icon: Icons.numbers_rounded,
                                        label: 'Virtual Account Number',
                                        value:
                                            number ??
                                            (loading
                                                ? 'Loading...'
                                                : 'Unavailable'),
                                        trailing: number != null
                                            ? IconButton(
                                                tooltip: 'Copy account number',
                                                onPressed: () =>
                                                    _copyAccountNumber(
                                                      context,
                                                      number,
                                                    ),
                                                icon: const Icon(
                                                  Icons.copy_rounded,
                                                  color: AppColors.cyan,
                                                ),
                                              )
                                            : loading
                                            ? null
                                            : IconButton(
                                                tooltip: 'Retry account number',
                                                onPressed: () => context
                                                    .read<QrPaymentCubit>()
                                                    .loadMyQrCode(userId),
                                                icon: const Icon(
                                                  Icons.refresh,
                                                  color: AppColors.cyan,
                                                ),
                                              ),
                                      ),
                                      if (qrState.errorMessage != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 12,
                                          ),
                                          child: Text(
                                            qrState.errorMessage!,
                                            style: const TextStyle(
                                              color: AppColors.error,
                                            ),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                              _DetailTile(
                                icon: Icons.email_outlined,
                                label: 'Email',
                                value: user?.email ?? 'Not available',
                              ),
                              const _DetailTile(
                                icon: Icons.account_balance_outlined,
                                label: 'Wallet',
                                value: 'Paymate',
                              ),
                              const _DetailTile(
                                icon: Icons.account_balance_wallet_outlined,
                                label: 'Account Type',
                                value: 'Digital Wallet',
                              ),
                              _DetailTile(
                                icon: Icons.currency_exchange,
                                label: 'Currency',
                                value: account.currency,
                              ),
                              _DetailTile(
                                icon: Icons.calendar_today_outlined,
                                label: 'Account Created',
                                value: createdDate,
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: () {
                                  if (!_ownsSession(context)) return;
                                  Navigator.push<void>(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => const MyQrScreen(),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.qr_code_rounded),
                                label: const Text('My Payment QR'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.cyan,
                                  minimumSize: const Size(double.infinity, 50),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  const _DetailTile({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.cyan),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                SelectableText(
                  value,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
