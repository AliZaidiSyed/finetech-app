import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/pin_recovery_cubit.dart';
import '../cubit/pin_recovery_state.dart';
import '../widgets/pin_input_field.dart';

import 'reset_pin_screen.dart';

class ForgotPinScreen extends StatelessWidget {
  const ForgotPinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PinRecoveryCubit>(
      create: (_) => getIt<PinRecoveryCubit>(),
      child: const ForgotPinView(),
    );
  }
}

class ForgotPinView extends StatefulWidget {
  const ForgotPinView({super.key});

  @override
  State<ForgotPinView> createState() => _ForgotPinViewState();
}

class _ForgotPinViewState extends State<ForgotPinView> {
  final _passwordController = TextEditingController();

  Timer? _timer;

  @override
  void initState() {
    super.initState();

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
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

  Future<void> _requestOtp() async {
    final cubit = context.read<PinRecoveryCubit>();

    if (!cubit.state.canResend) return;

    final password = _passwordController.text;

    if (password.isEmpty) {
      _showMessage('Enter your account password.');
      return;
    }

    FocusScope.of(context).unfocus();

    _passwordController.clear();

    if (cubit.state.hasChallenge) {
      await cubit.resendOtp(password: password);
    } else {
      await cubit.requestOtp(password: password);
    }
  }

  Future<void> _verifyEmail() async {
    final cubit = context.read<PinRecoveryCubit>();

    if (cubit.state.isBusy) return;

    final password = _passwordController.text;

    if (password.isEmpty) {
      _showMessage('Enter your account password first.');
      return;
    }

    FocusScope.of(context).unfocus();

    _passwordController.clear();

    await cubit.sendVerificationEmail(password: password);
  }

  String _formatTime(Duration duration) {
    final totalSeconds = (duration.inMilliseconds / 1000).ceil();

    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');

    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');

    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PinRecoveryCubit, PinRecoveryState>(
      listener: (context, state) {
        if (state.status == PinRecoveryStatus.codeSent) {
          _passwordController.clear();
        }

        if (state.status == PinRecoveryStatus.success) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('Transaction PIN reset successfully.'),
                backgroundColor: Color(0xFF16865A),
                behavior: SnackBarBehavior.floating,
              ),
            );

          Navigator.of(context).pop(true);
        }
      },
      builder: (context, state) {
        final showReset =
            state.hasChallenge && !state.emailVerificationRequired;

        return PopScope(
          canPop: !state.isBusy,
          child: Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              title: Text(showReset ? 'Reset PIN' : 'Forgot PIN'),
              backgroundColor: AppColors.background,
              foregroundColor: AppColors.white,
              elevation: 0,
              automaticallyImplyLeading: !state.isBusy,
            ),
            body: Container(
              width: double.infinity,
              height: double.infinity,
              decoration: const BoxDecoration(
                gradient: AppGradients.background,
              ),
              child: Center(
                child: SizedBox(
                  width: 720,
                  height: double.infinity,
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: showReset
                          ? ResetPinScreen(state: state)
                          : _buildRequestForm(state),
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

  Widget _buildRequestForm(PinRecoveryState state) {
    final isRequesting = state.status == PinRecoveryStatus.requestingCode;

    final isVerifying = state.status == PinRecoveryStatus.sendingVerification;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),

        Center(
          child: Container(
            height: 86,
            width: 86,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppGradients.primary,
            ),
            child: const Icon(
              Icons.lock_reset_rounded,
              color: AppColors.white,
              size: 43,
            ),
          ),
        ),

        const SizedBox(height: 24),

        const Text(
          'Forgot Transaction PIN?',

          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.white,
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 12),

        const Text(
          'Verify your account password to receive '
          'a recovery code on your registered email.',

          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
            height: 1.6,
          ),
        ),

        const SizedBox(height: 30),

        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.glassBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.cyan,
                    size: 24,
                  ),

                  SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      'Verify Your Identity',

                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              PinInputField(
                controller: _passwordController,
                label: 'Account Password',
                isPassword: true,
                enabled: !state.isBusy,
              ),

              const SizedBox(height: 14),

              const Text(
                'Your account password will be verified '
                'through Firebase Authentication.',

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

        if (state.emailVerificationRequired) ...[
          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.35),
              ),
            ),
            child: const Text(
              'Your registered email must be verified. '
              'Enter your password and tap Send Verification '
              'Email. Open the link in your inbox, then return '
              'here and enter your password again.',

              style: TextStyle(
                color: AppColors.warning,
                fontSize: 13,
                height: 1.6,
              ),
            ),
          ),
        ],

        const SizedBox(height: 26),

        ElevatedButton(
          onPressed: state.canResend ? _requestOtp : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF7955DB),
            foregroundColor: AppColors.white,
            disabledBackgroundColor: AppColors.surfaceLight,
            minimumSize: const Size(double.infinity, 56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: isRequesting
              ? const SizedBox(
                  width: 23,
                  height: 23,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.white,
                  ),
                )
              : Text(
                  state.canResend
                      ? 'Send Recovery Code'
                      : state.isBusy
                      ? 'Please wait'
                      : 'Retry in '
                            '${_formatTime(state.resendRemaining)}',

                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),

        const SizedBox(height: 14),

        OutlinedButton.icon(
          onPressed: state.isBusy ? null : _verifyEmail,
          icon: isVerifying
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.cyan,
                  ),
                )
              : const Icon(Icons.mark_email_unread_outlined),

          label: Text(
            isVerifying ? 'Sending Verification...' : 'Send Verification Email',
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
              Icon(Icons.shield_outlined, color: AppColors.cyan, size: 25),

              SizedBox(width: 12),

              Expanded(
                child: Text(
                  'Your recovery code will expire after '
                  '10 minutes. Never share your OTP, '
                  'password or transaction PIN.',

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

        const SizedBox(height: 20),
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
