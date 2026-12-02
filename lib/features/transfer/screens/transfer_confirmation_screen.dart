import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../../transaction_pin/widgets/pin_input_field.dart';

import '../bloc/transfer_bloc.dart';
import '../bloc/transfer_event.dart';
import '../bloc/transfer_state.dart';

import 'transfer_success_screen.dart';

class TransferConfirmationScreen extends StatefulWidget {
  final String? requestId;
  const TransferConfirmationScreen({super.key, this.requestId});

  @override
  State<TransferConfirmationScreen> createState() =>
      _TransferConfirmationScreenState();
}

class _TransferConfirmationScreenState
    extends State<TransferConfirmationScreen> {
  late final String _requestId = widget.requestId ?? const Uuid().v4();

  final TextEditingController _pinController = TextEditingController();

  bool _openingSuccess = false;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  void _confirmTransfer() {
    final bloc = context.read<TransferBloc>();

    final state = bloc.state;

    if (state.status == TransferStatus.loading ||
        state.status == TransferStatus.submitting ||
        state.status == TransferStatus.checking ||
        state.status == TransferStatus.success ||
        state.isCodeLoading) {
      return;
    }

    if (state.status == TransferStatus.unknown && !bloc.canRetryUnknown) {
      return;
    }

    final pin = _pinController.text;

    if (!RegExp(r'^[0-9]{6}$').hasMatch(pin)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Please enter your 6-digit transaction PIN.'),
          ),
        );

      return;
    }

    FocusScope.of(context).unfocus();

    _pinController.clear();

    bloc.add(TransferSubmitted(_requestId, pin: pin));
  }

  void _checkTransferStatus() {
    context.read<TransferBloc>().add(TransferStatusRequested(_requestId));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TransferBloc, TransferState>(
      listener: (context, state) {
        if (state.status == TransferStatus.cancelled) {
          Navigator.pop(context);
          return;
        }
        if (state.status == TransferStatus.failure &&
            state.errorMessage != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: const Color(0xFFB3263C),
                behavior: SnackBarBehavior.floating,
              ),
            );
        }

        if (state.status == TransferStatus.success &&
            state.result != null &&
            !_openingSuccess) {
          _openingSuccess = true;

          final bloc = context.read<TransferBloc>();

          Navigator.pushReplacement(
            context,

            MaterialPageRoute(
              builder: (_) => BlocProvider.value(
                value: bloc,
                child: const TransferSuccessScreen(),
              ),
            ),
          );
        }
      },
      builder: (context, state) {
        final beneficiary = state.selectedBeneficiary;

        final bloc = context.read<TransferBloc>();

        final isSubmitting = state.status == TransferStatus.submitting;

        final isChecking = state.status == TransferStatus.checking;

        final isUnknown = state.status == TransferStatus.unknown;

        final isSuccess = state.status == TransferStatus.success;

        final isBusy =
            isSubmitting ||
            isChecking ||
            state.status == TransferStatus.loading ||
            state.isCodeLoading;

        final canSubmit =
            beneficiary != null &&
            !isBusy &&
            !isSuccess &&
            (!isUnknown || bloc.canRetryUnknown);

        final canLeave = !isBusy && !isSuccess;

        return PopScope(
          canPop: canLeave,
          child: Scaffold(
            backgroundColor: const Color(0xFF0B1023),
            appBar: AppBar(
              title: const Text('Confirm Transfer'),
              backgroundColor: const Color(0xFF0B1023),
              foregroundColor: AppColors.white,
              elevation: 0,
              automaticallyImplyLeading: canLeave,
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
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 16),

                          Center(
                            child: Container(
                              width: 80,
                              height: 80,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFF7955DB),
                                    Color(0xFF392865),
                                  ],
                                ),
                              ),
                              child: const Icon(
                                Icons.arrow_outward_rounded,

                                color: AppColors.white,
                                size: 40,
                              ),
                            ),
                          ),

                          const SizedBox(height: 22),

                          const Text(
                            'You are sending',

                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),

                          const SizedBox(height: 8),

                          Text(
                            'PKR ${state.amount.toStringAsFixed(2)}',

                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 30),

                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: _cardDecoration(),
                            child: Column(
                              children: [
                                _detailRow(
                                  'Recipient',
                                  beneficiary?.name ?? '',
                                ),

                                const Divider(
                                  color: Colors.white12,
                                  height: 30,
                                ),

                                _detailRow(
                                  'Bank',
                                  beneficiary?.displayBankName ?? '',
                                ),

                                const Divider(
                                  color: Colors.white12,
                                  height: 30,
                                ),

                                _detailRow(
                                  'Account Number',
                                  beneficiary?.maskedAccountNumber ?? '',
                                ),

                                const Divider(
                                  color: Colors.white12,
                                  height: 30,
                                ),

                                _detailRow('Transfer Fee', 'PKR 0.00'),

                                const Divider(
                                  color: Colors.white12,
                                  height: 30,
                                ),

                                _detailRow(
                                  'Total Amount',

                                  'PKR ${state.amount.toStringAsFixed(2)}',
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 24),

                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: _cardDecoration(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.shield_outlined,

                                      color: AppColors.cyan,
                                      size: 25,
                                    ),

                                    SizedBox(width: 10),

                                    Expanded(
                                      child: Text(
                                        'Transaction Security',

                                        style: TextStyle(
                                          color: AppColors.white,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 12),

                                const Text(
                                  'Enter your 6-digit PIN '
                                  'to authorize this transaction.',

                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                    height: 1.5,
                                  ),
                                ),

                                const SizedBox(height: 18),

                                PinInputField(
                                  controller: _pinController,
                                  label: 'Transaction PIN',
                                  enabled: canSubmit,
                                ),

                                const SizedBox(height: 14),

                                const Row(
                                  children: [
                                    Icon(
                                      Icons.lock_outline,

                                      color: AppColors.cyan,
                                      size: 16,
                                    ),

                                    SizedBox(width: 8),

                                    Expanded(
                                      child: Text(
                                        'Never share your '
                                        'transaction PIN.',

                                        style: TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          if (state.errorMessage != null) ...[
                            const SizedBox(height: 18),

                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isUnknown
                                    ? Colors.orange.withOpacity(0.10)
                                    : Colors.red.withOpacity(0.10),

                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isUnknown
                                      ? Colors.orange.withOpacity(0.35)
                                      : Colors.redAccent.withOpacity(0.35),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.info_outline,

                                    size: 20,
                                    color: isUnknown
                                        ? Colors.orangeAccent
                                        : Colors.redAccent,
                                  ),

                                  const SizedBox(width: 10),

                                  Expanded(
                                    child: Text(
                                      state.errorMessage!,

                                      style: TextStyle(
                                        color: isUnknown
                                            ? Colors.orangeAccent
                                            : Colors.redAccent,

                                        fontSize: 13,
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 24),

                          ElevatedButton(
                            onPressed: canSubmit ? _confirmTransfer : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.purple,
                              foregroundColor: AppColors.white,
                              disabledBackgroundColor: AppColors.surface,
                              minimumSize: const Size(double.infinity, 56),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: isSubmitting
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: AppColors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : Text(
                                    isUnknown
                                        ? 'Retry Same Transfer'
                                        : 'Confirm & Pay',

                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),

                          if (isUnknown || isChecking) ...[
                            const SizedBox(height: 14),

                            OutlinedButton.icon(
                              onPressed: isChecking
                                  ? null
                                  : _checkTransferStatus,
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(
                                isChecking
                                    ? 'Checking...'
                                    : 'Check Transfer Status',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.cyan,
                                minimumSize: const Size(double.infinity, 50),
                                side: const BorderSide(color: AppColors.cyan),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: 24),

                          if (isUnknown && !isBusy) ...[
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: () async {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (dialogContext) => AlertDialog(
                                    title: const Text(
                                      'Cancel unresolved transfer?',
                                    ),
                                    content: const Text(
                                      'If it already completed, the result will be shown. Otherwise this request will be blocked from transferring funds.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogContext, false),
                                        child: const Text('Keep'),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogContext, true),
                                        child: const Text('Cancel transfer'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed == true && context.mounted) {
                                  bloc.add(
                                    TransferCancellationRequested(_requestId),
                                  );
                                }
                              },
                              child: const Text('Cancel unresolved transfer'),
                            ),
                          ],
                          const SizedBox(height: 20),

                          const Text(
                            'Secure Transactions',

                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),

                          const SizedBox(height: 20),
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

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white.withOpacity(0.05),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withOpacity(0.12)),
    );
  }

  Widget _detailRow(String label, String value) {
    return Row(
      children: [
        Text(
          label,

          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),

        const SizedBox(width: 16),

        Expanded(
          child: Text(
            value,

            textAlign: TextAlign.end,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
