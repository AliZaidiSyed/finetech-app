import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';
import '../repository/settings_repository.dart';

class ChangePasswordScreen extends StatefulWidget {
  final String userId;

  const ChangePasswordScreen({super.key, required this.userId});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();

  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();

    super.dispose();
  }

  Future<void> _updatePassword() async {
    final cubit = context.read<SettingsCubit>();

    if (!cubit.ownsSession(widget.userId) || cubit.state.isBusy) {
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    final currentPassword = _currentController.text;
    final newPassword = _newController.text;
    final confirmPassword = _confirmController.text;

    _currentController.clear();
    _newController.clear();
    _confirmController.clear();

    final updated = await cubit.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
      confirmPassword: confirmPassword,
    );

    if (!mounted || !cubit.ownsSession(widget.userId)) {
      return;
    }

    if (updated && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, state) {
        final authorized = context.read<SettingsCubit>().ownsSession(
          widget.userId,
        );

        return PopScope(
          canPop: !state.isChangingPassword,
          child: Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              title: const Text('Change Password'),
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

                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          )
                        : Form(
                            key: _formKey,
                            child: ListView(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,

                              padding: const EdgeInsets.all(20),
                              children: [
                                const SizedBox(height: 16),

                                Center(
                                  child: Container(
                                    width: 90,
                                    height: 90,
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceLight,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.glassBorder,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.verified_user_outlined,

                                      color: AppColors.cyan,
                                      size: 45,
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 28),

                                const Text(
                                  'Secure Your Account',

                                  style: TextStyle(
                                    color: AppColors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),

                                const SizedBox(height: 10),

                                const Text(
                                  'Verify your current password '
                                  'before creating a new one.',

                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                    height: 1.5,
                                  ),
                                ),

                                const SizedBox(height: 28),

                                _passwordField(
                                  label: 'Current Password',
                                  controller: _currentController,
                                  enabled: !state.isBusy,
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Enter your current password.';
                                    }

                                    return null;
                                  },
                                ),

                                const SizedBox(height: 20),

                                _passwordField(
                                  label: 'New Password',
                                  controller: _newController,
                                  enabled: !state.isBusy,
                                  validator: (value) {
                                    final password = value ?? '';

                                    final error =
                                        SettingsRepository.validateNewPassword(
                                          password,
                                        );

                                    if (error != null) {
                                      return error;
                                    }

                                    if (password == _currentController.text) {
                                      return 'Choose a different password.';
                                    }

                                    return null;
                                  },
                                ),

                                const SizedBox(height: 20),

                                _passwordField(
                                  label: 'Confirm New Password',
                                  controller: _confirmController,
                                  enabled: !state.isBusy,
                                  validator: (value) {
                                    if (value == null ||
                                        value.isEmpty ||
                                        value != _newController.text) {
                                      return 'Passwords do not match.';
                                    }

                                    return null;
                                  },
                                ),

                                const SizedBox(height: 12),

                                const Text(
                                  'Use at least 8 characters and '
                                  'choose a strong, unique password.',

                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                    height: 1.5,
                                  ),
                                ),

                                if (state.errorMessage != null) ...[
                                  const SizedBox(height: 18),

                                  Text(
                                    state.errorMessage!,

                                    style: const TextStyle(
                                      color: AppColors.error,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 28),

                                Container(
                                  decoration: BoxDecoration(
                                    gradient: AppGradients.primary,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: ElevatedButton.icon(
                                    onPressed: state.isBusy
                                        ? null
                                        : _updatePassword,

                                    icon: state.isChangingPassword
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              color: AppColors.white,
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.lock_reset_rounded),

                                    label: Text(
                                      state.isChangingPassword
                                          ? 'Updating Password...'
                                          : 'Update Password',
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      foregroundColor: AppColors.white,
                                      shadowColor: Colors.transparent,

                                      disabledBackgroundColor:
                                          AppColors.surfaceLight,

                                      minimumSize: const Size(
                                        double.infinity,
                                        54,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _passwordField({
    required String label,

    required TextEditingController controller,

    required bool enabled,

    required String? Function(String?) validator,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.visiblePassword,
      validator: validator,
      style: const TextStyle(color: AppColors.white),
      cursorColor: AppColors.cyan,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
        ),
        prefixIcon: const Icon(
          Icons.lock_outline_rounded,

          color: AppColors.cyan,
        ),
        filled: true,
        fillColor: AppColors.surface,
        errorMaxLines: 2,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.cyan),
        ),
      ),
    );
  }
}
