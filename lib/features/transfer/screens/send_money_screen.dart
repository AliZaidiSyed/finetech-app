import 'package:finetech_app/features/transfer/widgets/amount_input.dart';
import 'package:finetech_app/core/utils/validators.dart';
import 'package:finetech_app/core/utils/formatters.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../bloc/transfer_bloc.dart';
import '../bloc/transfer_event.dart';
import '../bloc/transfer_state.dart';
import 'transfer_confirmation_screen.dart';

class SendMoneyScreen extends StatelessWidget {
  final double availableBalance;
  final String? qrCode;

  const SendMoneyScreen({
    super.key,
    required this.availableBalance,
    this.qrCode,
  });

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthBloc>().state.user?.uid ?? '';

    return BlocProvider(
      create: (_) =>
          getIt<TransferBloc>()..add(TransferStarted(uid, qrCode: qrCode)),
      child: _SendMoneyView(availableBalance: availableBalance, qrCode: qrCode),
    );
  }
}

class _SendMoneyView extends StatefulWidget {
  final double availableBalance;
  final String? qrCode;

  const _SendMoneyView({required this.availableBalance, this.qrCode});

  @override
  State<_SendMoneyView> createState() => _SendMoneyViewState();
}

class _SendMoneyViewState extends State<_SendMoneyView> {
  final _amountController = TextEditingController();
  final _accountNumberController = TextEditingController();
  String? _manualCode;
  String? get _recipientCode => widget.qrCode ?? _manualCode;
  bool _openingConfirmation = false;

  bool _isBusy(TransferState state) =>
      state.isCodeLoading ||
      state.status == TransferStatus.initial ||
      state.status == TransferStatus.loading ||
      state.status == TransferStatus.submitting ||
      state.status == TransferStatus.checking ||
      state.status == TransferStatus.success ||
      state.status == TransferStatus.cancelled;

  Future<void> _openConfirmation(TransferBloc bloc, {String? requestId}) async {
    if (_openingConfirmation) return;
    setState(() => _openingConfirmation = true);
    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BlocProvider.value(
            value: bloc,
            child: TransferConfirmationScreen(requestId: requestId),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _openingConfirmation = false);
        if (bloc.state.status == TransferStatus.cancelled) {
          _amountController.clear();
          final uid = context.read<AuthBloc>().state.user?.uid ?? '';
          bloc.add(TransferStarted(uid, qrCode: widget.qrCode, accountNumber: _manualCode));
        }
      }
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _accountNumberController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _findRecipient() {
    final bloc = context.read<TransferBloc>();
    if (_openingConfirmation ||
        _isBusy(bloc.state) ||
        bloc.state.status == TransferStatus.unknown ||
        !bloc.initialized ||
        _manualCode != null)
      return;

    final number = _accountNumberController.text.trim().toUpperCase();
    if (!RegExp(r'^FT[A-F0-9]{22}$').hasMatch(number)) {
      _showMessage('Enter a valid virtual account number.');
      return;
    }

    final uid = context.read<AuthBloc>().state.user?.uid ?? '';
    if (uid.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() => _manualCode = number);
    _amountController.clear();
    bloc.add(TransferStarted(uid, accountNumber: number));
  }

  void _useSavedPayees() {
    final bloc = context.read<TransferBloc>();
    if (_openingConfirmation ||
        _isBusy(bloc.state) ||
        bloc.state.status == TransferStatus.unknown)
      return;

    final uid = context.read<AuthBloc>().state.user?.uid ?? '';
    if (uid.isEmpty) return;

    setState(() => _manualCode = null);
    _accountNumberController.clear();
    _amountController.clear();
    bloc.add(TransferStarted(uid));
  }

  Future<void> _continue() async {
    final bloc = context.read<TransferBloc>();
    final state = bloc.state;

    if (_openingConfirmation || _isBusy(state) || !bloc.initialized) return;
    if (state.status == TransferStatus.unknown) {
      await _openConfirmation(bloc, requestId: bloc.activeRequestId);
      return;
    }
    if (state.selectedBeneficiary == null) {
      _showMessage('Select a recipient.');
      return;
    }

    if (_recipientCode != null &&
        (state.selectedBeneficiary!.accountNumber != _recipientCode ||
            !state.selectedBeneficiary!.isDirectPayment ||
            state.selectedBeneficiary!.isQrPayment != (widget.qrCode != null) ||
            state.selectedBeneficiary!.isManualTransfer != (_manualCode != null))) {
      _showMessage('Verify the recipient first.');
      return;
    }
    if (_recipientCode == null && state.selectedBeneficiary!.isDirectPayment) {
      _showMessage('Select a saved payee first.');
      return;
    }

    final amount = int.tryParse(_amountController.text.trim());

    if (amount == null || !AppValidators.validTransferAmount(amount)) {
      _showMessage('Enter PKR 1 to 50,000.');
      return;
    }

    if (amount > widget.availableBalance) {
      _showMessage('Insufficient virtual balance.');
      return;
    }

    bloc.add(TransferAmountChanged(amount));

    await _openConfirmation(bloc);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TransferBloc, TransferState>(
      listenWhen: (previous, current) =>
          current.errorMessage != null &&
          previous.errorMessage != current.errorMessage,
      listener: (context, state) {
        _showMessage(state.errorMessage!);
      },
      builder: (context, state) {
        final bloc = context.read<TransferBloc>();
        final recovering = state.status == TransferStatus.unknown;
        final locked =
            _openingConfirmation ||
            _isBusy(state) ||
            recovering ||
            !bloc.initialized;
        final balance = AppFormatters.amount(widget.availableBalance);

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.qrCode == null ? 'Send Money' : 'QR Payment'),
          ),
          body: Container(
            decoration: const BoxDecoration(gradient: AppGradients.background),
            child: Center(
              child: SizedBox(
                width: 720,
                height: double.infinity,
                child: SafeArea(
                  child: ListView(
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
                            const Text(
                              'Available Virtual Balance',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'PKR $balance',
                              style: const TextStyle(
                                color: AppColors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 28),

                      if (widget.qrCode == null && !recovering) ...[
                        if (_manualCode == null) ...[
                          const Text(
                            'Send to Account Number',
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _accountNumberController,
                            enabled: !locked,
                            textCapitalization: TextCapitalization.characters,
                            autocorrect: false,
                            enableSuggestions: false,
                            maxLength: 24,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[A-Za-z0-9]'),
                              ),
                            ],
                            style: const TextStyle(color: AppColors.white),
                            decoration: const InputDecoration(
                              labelText: 'Virtual Account Number',
                              hintText: 'Paste recipient account number',
                              border: OutlineInputBorder(),
                              counterText: '',
                            ),
                            onSubmitted: locked
                                ? null
                                : (_) => _findRecipient(),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: locked ? null : _findRecipient,
                            icon: const Icon(Icons.person_search_outlined),
                            label: const Text('Find Recipient'),
                          ),
                        ] else
                          OutlinedButton.icon(
                            onPressed: _isBusy(state) || _openingConfirmation
                                ? null
                                : _useSavedPayees,
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Change Recipient'),
                          ),
                        const SizedBox(height: 26),
                      ],

                      Text(
                        _recipientCode != null || recovering
                            ? 'Payment Recipient'
                            : 'Select Beneficiary',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 14),

                      if (state.status == TransferStatus.loading)
                        const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.cyan,
                          ),
                        )
                      else if ((_recipientCode != null || recovering) &&
                          state.selectedBeneficiary != null)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.glassBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.selectedBeneficiary!.name,
                                style: const TextStyle(
                                  color: AppColors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              SelectableText(
                                state.selectedBeneficiary!.accountNumber,
                                style: const TextStyle(color: AppColors.cyan),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                recovering
                                    ? 'Previous pending transfer • PKR ${state.amount}'
                                    : 'Registered recipient',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (_recipientCode != null)
                        Text(
                          state.errorMessage ?? 'Verifying recipient...',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        )
                      else if (state.beneficiaries.isEmpty)
                        const Text(
                          'No eligible payees found.\n'
                          'First add a payee from Dashboard → Payees.\n'
                          'Bank Name: Paymate',
                          style: TextStyle(color: AppColors.textSecondary),
                        )
                      else
                        DropdownButtonFormField<String>(
                          value: state.selectedBeneficiaryId,
                          isExpanded: true,
                          dropdownColor: const Color(0xFF282044),
                          decoration: InputDecoration(
                            labelText: 'Choose Payee',
                            filled: true,
                            fillColor: AppColors.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          items: state.beneficiaries.map((payee) {
                            return DropdownMenuItem(
                              value: payee.id,
                              child: Text(
                                '${payee.name} • '
                                '${payee.maskedAccountNumber}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: locked
                              ? null
                              : (id) {
                                  if (id != null) {
                                    context.read<TransferBloc>().add(
                                      TransferPayeeSelected(id),
                                    );
                                  }
                                },
                        ),

                      const SizedBox(height: 26),

                      if (!recovering)
                        AmountInput(
                          controller: _amountController,
                          enabled: !locked,
                        ),

                      const SizedBox(height: 14),

                      const Text(
                        'Whole PKR amounts only. '
                        'Maximum PKR 50,000 per transfer.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),

                      if (!bloc.initialized &&
                          state.status == TransferStatus.failure)
                        TextButton(
                          onPressed: () {
                            final uid =
                                context.read<AuthBloc>().state.user?.uid ?? '';
                            bloc.add(
                              TransferStarted(uid, qrCode: widget.qrCode, accountNumber: _manualCode),
                            );
                          },
                          child: const Text('Retry loading transfer details'),
                        ),
                      const SizedBox(height: 30),

                      Container(
                        decoration: BoxDecoration(
                          gradient: AppGradients.primary,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ElevatedButton(
                          onPressed:
                              _openingConfirmation ||
                                  _isBusy(state) ||
                                  !bloc.initialized ||
                                  (!recovering &&
                                      state.selectedBeneficiary == null)
                              ? null
                              : _continue,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            shadowColor: Colors.transparent,
                            minimumSize: const Size(double.infinity, 54),
                          ),
                          child: Text(
                            recovering
                                ? 'Resume Pending Transfer'
                                : 'Continue to Confirmation',
                          ),
                        ),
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
  }
}
