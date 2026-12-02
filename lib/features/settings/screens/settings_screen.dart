import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';
import '../../accounts/screens/account_details_screen.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../../auth/bloc/auth_state.dart';
import '../../transaction_pin/screens/create_pin_screen.dart';
import '../../transaction_pin/screens/change_pin_screen.dart';
import '../../transaction_pin/screens/forget_pin_screen.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';
import 'change_password_screen.dart';

class SettingsScreen extends StatelessWidget {
  final String userId;

  const SettingsScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SettingsCubit>(
      key: ValueKey(userId),
      create: (_) => getIt<SettingsCubit>()..loadPreferences(userId),
      child: SettingsView(userId: userId),
    );
  }
}

class SettingsView extends StatefulWidget {
  final String userId;

  const SettingsView({super.key, required this.userId});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  bool _routeBusy = false;

  bool _ownsSession(AuthBloc authBloc, SettingsCubit cubit) =>
      !authBloc.isClosed &&
      authBloc.state.status == AuthStatus.authenticated &&
      authBloc.state.user?.uid == widget.userId &&
      cubit.ownsSession(widget.userId);

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surfaceLight,
          content: Text(
            message,
            style: const TextStyle(color: AppColors.white),
          ),
        ),
      );
  }

  Future<void> _withRoute(
    Future<void> Function(AuthBloc authBloc, SettingsCubit cubit) operation,
  ) async {
    if (_routeBusy) return;

    final authBloc = context.read<AuthBloc>();
    final cubit = context.read<SettingsCubit>();

    if (!_ownsSession(authBloc, cubit) ||
        authBloc.state.isLoading ||
        cubit.state.isBusy) {
      return;
    }

    setState(() {
      _routeBusy = true;
    });

    try {
      await operation(authBloc, cubit);
    } finally {
      if (mounted) {
        setState(() {
          _routeBusy = false;
        });
      }
    }
  }

  Future<void> _openAccountDetails() {
    return _withRoute((authBloc, cubit) async {
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(builder: (_) => const AccountDetailsScreen()),
      );
    });
  }

  Future<void> _openChangePassword() {
    return _withRoute((authBloc, cubit) async {
      cubit.clearError();

      final updated = await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => BlocProvider<SettingsCubit>.value(
            value: cubit,
            child: ChangePasswordScreen(userId: widget.userId),
          ),
        ),
      );

      if (!mounted || !_ownsSession(authBloc, cubit)) return;

      if (updated == true) {
        _showMessage('Password updated successfully.');
      }
    });
  }

  Future<void> _openPin({required bool recover}) {
    return _withRoute((authBloc, cubit) async {
      final status = await cubit.checkPinStatus();

      if (!mounted || !_ownsSession(authBloc, cubit) || status == null) {
        return;
      }

      final Widget destination;

      if (!status.hasPin) {
        destination = const CreatePinScreen();
      } else if (recover || status.isLocked) {
        destination = const ForgotPinScreen();
      } else {
        destination = const ChangePinScreen();
      }

      await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(builder: (_) => destination),
      );
    });
  }

  Future<void> _confirmLogout() {
    return _withRoute((authBloc, cubit) async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: AppColors.surface,
            icon: const Icon(
              Icons.logout_rounded,
              color: AppColors.error,
              size: 36,
            ),
            title: const Text(
              'Logout?',
              style: TextStyle(
                color: AppColors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: const Text(
              'Are you sure you want to log out of your account?',
              style: TextStyle(color: AppColors.textSecondary, height: 1.5),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: AppColors.background,
                ),
                child: const Text('Logout'),
              ),
            ],
          );
        },
      );

      if (!mounted ||
          confirmed != true ||
          !_ownsSession(authBloc, cubit) ||
          authBloc.state.isLoading) {
        return;
      }

      authBloc.add(const LogOutRequested());
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          previous.errorMessage != current.errorMessage &&
          current.errorMessage != null &&
          current.user?.uid == widget.userId,
      listener: (context, state) {
        _showMessage(state.errorMessage!);
      },
      builder: (context, authState) {
        return BlocBuilder<SettingsCubit, SettingsState>(
          builder: (context, state) {
            final cubit = context.read<SettingsCubit>();
            final authBloc = context.read<AuthBloc>();

            final authorized = _ownsSession(authBloc, cubit);

            final enabled =
                authorized &&
                !state.isBusy &&
                !authState.isLoading &&
                !_routeBusy;

            return Scaffold(
              backgroundColor: AppColors.background,
              appBar: AppBar(
                title: const Text('Settings'),
                backgroundColor: AppColors.background,
                foregroundColor: AppColors.white,
                elevation: 0,
              ),
              body: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: AppGradients.background,
                ),
                child: Center(
                  child: SizedBox(
                    width: 720,
                    height: double.infinity,
                    child: SafeArea(
                      child: !authorized
                          ? const Center(
                              child: Text(
                                'Please login again.',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            )
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                18,
                                20,
                                28,
                              ),
                              children: [
                                const Text(
                                  'Manage Account',
                                  style: TextStyle(
                                    color: AppColors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Manage your account and application preferences.',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                if (state.isBusy || authState.isLoading) ...[
                                  const LinearProgressIndicator(
                                    color: AppColors.cyan,
                                    backgroundColor: AppColors.surfaceLight,
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                if (state.errorMessage != null) ...[
                                  _errorPanel(state.errorMessage!),
                                  const SizedBox(height: 16),
                                ],
                                _sectionTitle('ACCOUNT'),
                                _settingsTile(
                                  icon: Icons.account_balance_outlined,
                                  title: 'Account Details',
                                  subtitle: 'View your account details',
                                  onTap: enabled ? _openAccountDetails : null,
                                ),
                                const SizedBox(height: 24),
                                _sectionTitle('SECURITY'),
                                _settingsTile(
                                  icon: Icons.lock_outline_rounded,
                                  title: 'Change Password',
                                  subtitle: 'Update your login password',
                                  onTap: enabled ? _openChangePassword : null,
                                ),
                                const SizedBox(height: 12),
                                _settingsTile(
                                  icon: Icons.shield_outlined,
                                  title: 'Transaction PIN',
                                  subtitle: 'Create or change your PIN',
                                  onTap: enabled
                                      ? () => _openPin(recover: false)
                                      : null,
                                ),
                                const SizedBox(height: 12),
                                _settingsTile(
                                  icon: Icons.key_rounded,
                                  title: 'Forgot Transaction PIN',
                                  subtitle: 'Recover your transaction PIN',
                                  onTap: enabled
                                      ? () => _openPin(recover: true)
                                      : null,
                                ),
                                const SizedBox(height: 24),
                                _sectionTitle('PREFERENCES'),
                                _buildBalancePreference(state, cubit, enabled),
                                const SizedBox(height: 24),
                                _sectionTitle('APPLICATION'),
                                _settingsTile(
                                  icon: Icons.logout_rounded,
                                  title: 'Logout',
                                  subtitle: 'Sign out of your account',
                                  iconColor: AppColors.error,
                                  onTap: enabled ? _confirmLogout : null,
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildBalancePreference(
    SettingsState state,
    SettingsCubit cubit,
    bool enabled,
  ) {
    if (!state.hasPreferences) {
      return _settingsTile(
        icon: Icons.visibility_off_outlined,
        title: 'Hide Balance by Default',
        subtitle: state.isLoading
            ? 'Loading preference...'
            : 'Preference unavailable. Tap to retry.',
        onTap: enabled ? () => cubit.loadPreferences(widget.userId) : null,
      );
    }

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.glassBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        secondary: const Icon(
          Icons.visibility_off_outlined,
          color: AppColors.cyan,
        ),
        title: const Text(
          'Hide Balance by Default',
          style: TextStyle(
            color: AppColors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: const Text(
          'Hide amounts on Home and Financial Analytics. Saved on this device.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        value: state.hideBalance!,
        onChanged: enabled
            ? (value) {
                cubit.setHideBalance(value);
              }
            : null,
      ),
    );
  }

  Widget _settingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    Color iconColor = AppColors.cyan,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.glassBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        enabled: onTap != null,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 23),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: iconColor == AppColors.error
                ? AppColors.error
                : AppColors.white,
            fontSize: 14,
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
          size: 15,
        ),
        onTap: onTap,
      ),
    );
  }

  Widget _errorPanel(String message) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.20)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.error,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
