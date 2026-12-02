import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';

import '../cubit/pin_recovery_cubit.dart';
import '../cubit/pin_recovery_state.dart';
import '../widgets/pin_input_field.dart';

class ResetPinScreen extends StatefulWidget {
  final PinRecoveryState state;

  const ResetPinScreen({super.key, required this.state});

  @override
  State<ResetPinScreen> createState() => _ResetPinScreenState();
}

class _ResetPinScreenState extends State<ResetPinScreen> {
  final _otpController = TextEditingController();

  final _newPinController = TextEditingController();

  final _confirmPinController = TextEditingController();

  final _passwordController = TextEditingController();

  void _clearFields() {
    _otpController.clear();
    _newPinController.clear();
    _confirmPinController.clear();
    _passwordController.clear();
  }

  @override
  void dispose() {
    _otpController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  String _formatTime(Duration duration) {
    final totalSeconds = (duration.inMilliseconds / 1000).ceil();

    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');

    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');

    return '$minutes:$seconds';
  }

  bool _isWeakPin(String pin) {
    const weakPins = ['123456', '654321', '112233', '121212', '123123'];

    return weakPins.contains(pin) || RegExp(r'^(\d)\1{5}$').hasMatch(pin);
  }

  Future<void> _resetPin() async {
    final cubit = context.read<PinRecoveryCubit>();

    final state = cubit.state;

    if (!state.canReset) return;

    if (state.isOtpExpired) {
      _showMessage('Recovery code expired. Request a new code.');
      return;
    }

    final otp = _otpController.text;

    final newPin = _newPinController.text;

    final confirmPin = _confirmPinController.text;

    final password = _passwordController.text;

    if (!RegExp(r'^[0-9]{8}$').hasMatch(otp)) {
      _showMessage('Enter the 8-digit email verification code.');
      return;
    }

    if (!RegExp(r'^[0-9]{6}$').hasMatch(newPin)) {
      _showMessage('Enter a valid 6-digit transaction PIN.');
      return;
    }

    if (_isWeakPin(newPin)) {
      _showMessage('Please choose a stronger transaction PIN.');
      return;
    }

    if (newPin != confirmPin) {
      _showMessage('New PINs do not match.');
      return;
    }

    if (password.isEmpty) {
      _showMessage('Enter your account password.');
      return;
    }

    FocusScope.of(context).unfocus();

    _clearFields();

    await cubit.resetPin(
      otp: otp,
      newPin: newPin,
      confirmPin: confirmPin,
      password: password,
    );
  }

  Future<void> _resendOtp() async {
    final cubit = context.read<PinRecoveryCubit>();

    if (!cubit.state.canResend) return;

    final password = _passwordController.text;

    if (password.isEmpty) {
      _showMessage('Enter your account password to request a new code.');
      return;
    }

    FocusScope.of(context).unfocus();

    _clearFields();

    await cubit.resendOtp(password: password);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;

    final isResetting = state.status == PinRecoveryStatus.resettingPin;

    final isResending = state.status == PinRecoveryStatus.requestingCode;

    final canReset = state.canReset && !state.isOtpExpired;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),

        Center(
          child: Container(
            height: 82,
            width: 82,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF7955DB), Color(0xFF3E287C)],
              ),
            ),
            child: const Icon(
              Icons.lock_reset_rounded,
              size: 42,
              color: AppColors.white,
            ),
          ),
        ),

        const SizedBox(height: 22),

        const Text(
          'Create New PIN',

          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.white,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 10),

        const Text(
          'Enter the verification code sent to your '
          'registered email and choose a new transaction PIN.',

          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
            height: 1.6,
          ),
        ),

        const SizedBox(height: 24),

        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: state.isOtpExpired
                ? AppColors.error.withValues(alpha: 0.10)
                : AppColors.success.withValues(alpha: 0.10),

            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: state.isOtpExpired
                  ? AppColors.error.withValues(alpha: 0.35)
                  : AppColors.success.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              Icon(
                state.isOtpExpired ? Icons.error_outline : Icons.timer_outlined,

                color: state.isOtpExpired ? AppColors.error : AppColors.success,
                size: 24,
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Text(
                  state.isOtpExpired
                      ? 'Verification code expired'
                      : 'Code expires in '
                            '${_formatTime(state.remainingTime)}',

                  style: TextStyle(
                    color: state.isOtpExpired
                        ? AppColors.error
                        : AppColors.success,

                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.glassBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Email Verification Code',

                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 12),

              TextField(
                controller: _otpController,
                enabled: canReset,
                obscureText: true,
                keyboardType: TextInputType.number,
                enableSuggestions: false,
                autocorrect: false,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(8),
                ],
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 18,
                  letterSpacing: 3,
                ),
                decoration: InputDecoration(
                  labelText: '8-digit OTP',
                  labelStyle: const TextStyle(
                    color: AppColors.textSecondary,
                    letterSpacing: 0,
                  ),
                  prefixIcon: const Icon(
                    Icons.mail_outline,
                    color: AppColors.cyan,
                  ),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.06),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.glassBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: AppColors.cyan,
                      width: 1.5,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 22),

              const Divider(color: AppColors.glassBorder),

              const SizedBox(height: 14),

              const Text(
                'New Transaction PIN',

                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 16),

              PinInputField(
                controller: _newPinController,
                label: 'New 6-digit PIN',
                enabled: canReset,
              ),

              const SizedBox(height: 18),

              PinInputField(
                controller: _confirmPinController,
                label: 'Confirm New PIN',
                enabled: canReset,
              ),

              const SizedBox(height: 20),

              const Divider(color: AppColors.glassBorder),

              const SizedBox(height: 14),

              PinInputField(
                controller: _passwordController,
                label: 'Account Password',
                isPassword: true,
                enabled:
                    !state.isBusy && state.status != PinRecoveryStatus.success,
              ),

              const SizedBox(height: 12),

              const Text(
                'Re-enter your account password to reset '
                'your PIN or request another recovery code.',

                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),

        if (state.message != null) ...[
          const SizedBox(height: 18),

          _buildMessage(state),
        ],

        if (state.resetOutcomeUnknown) ...[
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'The previous PIN reset could not be '
              'confirmed. It may already have succeeded. '
              'Request a new recovery code if you still '
              'need to reset your PIN.',

              style: TextStyle(
                color: AppColors.warning,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],

        const SizedBox(height: 26),

        ElevatedButton(
          onPressed: canReset ? _resetPin : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF7955DB),
            foregroundColor: AppColors.white,
            disabledBackgroundColor: AppColors.surfaceLight,
            minimumSize: const Size(double.infinity, 56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: isResetting
              ? const SizedBox(
                  width: 23,
                  height: 23,
                  child: CircularProgressIndicator(
                    color: AppColors.white,
                    strokeWidth: 2.5,
                  ),
                )
              : const Text(
                  'Reset Transaction PIN',

                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
        ),

        const SizedBox(height: 18),

        Center(
          child: Text(
            'Did not receive the verification code?',

            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),

        const SizedBox(height: 8),

        OutlinedButton.icon(
          onPressed: state.canResend ? _resendOtp : null,
          icon: isResending
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.cyan,
                  ),
                )
              : const Icon(Icons.refresh_rounded),

          label: Text(
            isResending
                ? 'Sending New Code...'
                : state.canResend
                ? 'Resend OTP'
                : state.isBusy
                ? 'Please wait'
                : 'Resend in '
                      '${_formatTime(state.resendRemaining)}',
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.cyan,
            side: const BorderSide(color: AppColors.cyan),
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),

        const SizedBox(height: 24),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.glass,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.shield_outlined, color: AppColors.cyan, size: 24),

              SizedBox(width: 12),

              Expanded(
                child: Text(
                  'After a successful reset, your previous '
                  'transaction PIN will no longer work. '
                  'Your virtual balance and transaction '
                  'history will remain unchanged.',

                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),
      ],
    );
  }

  Widget _buildMessage(PinRecoveryState state) {
    final isError =
        state.status == PinRecoveryStatus.failure ||
        state.status == PinRecoveryStatus.resetUnknown;

    final color = isError ? AppColors.error : AppColors.success;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,

            color: color,
            size: 21,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              state.message!,

              style: TextStyle(color: color, fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
