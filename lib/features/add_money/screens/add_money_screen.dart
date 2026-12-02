import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';

import '../../../core/widgets/aurora_background.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/gradient_button.dart';

import '../cubit/add_money_cubit.dart';
import '../cubit/add_money_state.dart';
import '../repository/add_money_repository.dart';

class AddMoneyScreen extends StatelessWidget {
  final String userId;
  final bool isBalanceVisible;

  const AddMoneyScreen({
    super.key,
    required this.userId,
    this.isBalanceVisible = false,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AddMoneyCubit>(
      key: ValueKey(userId),

      create: (_) => getIt<AddMoneyCubit>()..loadAccount(userId),

      child: AddMoneyView(userId: userId, isBalanceVisible: isBalanceVisible),
    );
  }
}

class AddMoneyView extends StatefulWidget {
  final String userId;
  final bool isBalanceVisible;

  const AddMoneyView({
    super.key,
    required this.userId,
    required this.isBalanceVisible,
  });

  @override
  State<AddMoneyView> createState() => _AddMoneyViewState();
}

class _AddMoneyViewState extends State<AddMoneyView> {
  final TextEditingController _amountController = TextEditingController();

  bool _openingCheckout = false;

  final List<int> _quickAmounts = [1000, 5000, 10000];

  @override
  void dispose() {
    _amountController.dispose();

    super.dispose();
  }

  // Update Cubit and amount input together.
  void _selectQuickAmount(int amount) {
    if (_openingCheckout) return;

    if (context.read<AddMoneyCubit>().state.hasPending) {
      return;
    }

    final cubit = context.read<AddMoneyCubit>();

    if (!cubit.ownsSession(widget.userId) || !cubit.state.isReady) {
      return;
    }

    cubit.selectQuickAmount(amount);

    final text = amount.toString();

    _amountController.value = TextEditingValue(
      text: text,

      selection: TextSelection.collapsed(offset: text.length),
    );

    FocusScope.of(context).unfocus();
  }

  void _retry() {
    _amountController.clear();

    context.read<AddMoneyCubit>().loadAccount(widget.userId);
  }

  Future<void> _continuePayment() async {
    if (_openingCheckout) return;

    final cubit = context.read<AddMoneyCubit>();

    if (!cubit.ownsSession(widget.userId) || !cubit.state.canContinue) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _openingCheckout = true;
    });

    bool reloadAccount = false;

    try {
      final pending = await cubit.prepareTopUp(widget.userId);

      if (!mounted || !cubit.ownsSession(widget.userId)) {
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,

        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.surface,

          title: Text(
            cubit.state.hasPending ? 'Retry Top-up' : 'Confirm Top-up',

            style: const TextStyle(color: AppColors.white),
          ),

          content: Text(
            cubit.state.hasPending
                ? 'Resume your previous PKR '
                      '${pending.amount.toStringAsFixed(2)} '
                      'top-up?\n\nVirtual funds only.'
                : 'Add PKR '
                      '${pending.amount.toStringAsFixed(2)} '
                      'to your account?\n\nVirtual funds only.',

            style: const TextStyle(color: AppColors.textSecondary),
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),

              child: const Text(
                'Cancel',

                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),

            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),

              child: const Text(
                'Confirm',

                style: TextStyle(color: AppColors.cyan),
              ),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted || !cubit.ownsSession(widget.userId)) {
        return;
      }

      reloadAccount = true;

      final result = await cubit.submitTopUp(widget.userId, pending);

      if (!mounted || !cubit.ownsSession(widget.userId)) {
        return;
      }

      await showDialog<void>(
        context: context,
        barrierDismissible: false,

        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.surface,

          title: Icon(
            result.isCompleted
                ? Icons.check_circle_rounded
                : Icons.info_outline_rounded,

            color: result.isCompleted
                ? AppColors.cyan
                : AppColors.textSecondary,

            size: 60,
          ),

          content: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              Text(
                result.message,

                textAlign: TextAlign.center,

                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),

              if (result.isCompleted) ...[
                const SizedBox(height: 12),

                Text(
                  'PKR ${result.amount.toStringAsFixed(2)}',

                  style: const TextStyle(
                    color: AppColors.cyan,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),

              child: const Text(
                'Done',

                style: TextStyle(color: AppColors.cyan),
              ),
            ),
          ],
        ),
      );

      if (!mounted || !cubit.ownsSession(widget.userId)) {
        return;
      }

      await cubit.acknowledgeTopUp(widget.userId, result);
    } catch (error) {
      reloadAccount = true;

      if (mounted && cubit.ownsSession(widget.userId)) {
        final message = error is AddMoneyException
            ? error.message
            : 'Unable to confirm top-up. Please retry.';

        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      try {
        if (reloadAccount && mounted && cubit.ownsSession(widget.userId)) {
          await cubit.refreshAccount();
        }
      } finally {
        if (mounted) {
          setState(() {
            _openingCheckout = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        title: const Text('Add Money'),
        foregroundColor: AppColors.white,
        backgroundColor: AppColors.background,
        elevation: 0,
      ),

      body: AuroraBackground(
        child: SafeArea(
          top: false,

          child: BlocConsumer<AddMoneyCubit, AddMoneyState>(
            listenWhen: (previous, current) =>
                previous.status != current.status ||
                previous.hasPending != current.hasPending,

            listener: (context, state) {
              if (state.status == AddMoneyStatus.failure) {
                _amountController.clear();
              }

              if (state.isReady) {
                final value = state.amount == 0 ? '' : state.amount.toString();

                _amountController.value = TextEditingValue(
                  text: value,
                  selection: TextSelection.collapsed(offset: value.length),
                );
              }
            },

            builder: (context, state) {
              if (state.status == AddMoneyStatus.initial || state.isLoading) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.cyan),
                );
              }

              if (state.status == AddMoneyStatus.failure) {
                return _buildError(state);
              }

              final cubit = context.read<AddMoneyCubit>();

              if (!cubit.ownsSession(widget.userId)) {
                return const Center(
                  child: Text(
                    'Please login again.',

                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                );
              }

              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,

                padding: const EdgeInsets.all(20),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    _buildBalanceCard(state),

                    const SizedBox(height: 20),

                    _buildAmountCard(state),

                    const SizedBox(height: 24),

                    if (state.hasPending) ...[
                      const Text(
                        'A previous top-up is awaiting confirmation. '
                        'Retry to resolve it.',

                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),

                      const SizedBox(height: 16),
                    ],

                    _buildSummary(state),

                    const SizedBox(height: 24),

                    Opacity(
                      opacity: state.canContinue && !_openingCheckout ? 1 : 0.5,

                      child: GradientButton(
                        onPressed: state.canContinue && !_openingCheckout
                            ? _continuePayment
                            : null,

                        child: Text(
                          _openingCheckout
                              ? 'Please wait...'
                              : state.hasPending
                              ? 'Retry Top-up'
                              : 'Add Money',

                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Virtual funds only. No real money is added.',

                      textAlign: TextAlign.center,

                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),

                    const SizedBox(height: 20),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  // Display the balance using the dashboard privacy setting.
  Widget _buildBalanceCard(AddMoneyState state) {
    final balance = widget.isBalanceVisible
        ? state.balance?.toStringAsFixed(2) ?? '--'
        : '••••••';

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.cyan,
                size: 22,
              ),

              SizedBox(width: 10),

              Expanded(
                child: Text(
                  'Available Balance',

                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Text(
            'PKR $balance',

            style: const TextStyle(
              color: AppColors.cyan,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAmountCard(AddMoneyState state) {
    final cubit = context.read<AddMoneyCubit>();

    final showError = _amountController.text.isNotEmpty && !state.isValidAmount;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text(
            'Enter Amount',

            style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),

          const SizedBox(height: 12),

          TextField(
            controller: _amountController,
            enabled: !_openingCheckout && !state.hasPending,

            keyboardType: TextInputType.number,

            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(8),
            ],

            cursorColor: AppColors.cyan,

            style: const TextStyle(
              color: AppColors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),

            onChanged: cubit.updateAmount,

            decoration: InputDecoration(
              prefixText: 'PKR ',

              prefixStyle: const TextStyle(
                color: AppColors.cyan,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),

              hintText: '0',

              hintStyle: const TextStyle(color: AppColors.textMuted),

              errorText: showError ? 'Enter PKR 1 to 50,000' : null,

              errorStyle: const TextStyle(color: AppColors.error),

              enabledBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.glassBorder),
              ),

              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.cyan),
              ),
            ),
          ),

          const SizedBox(height: 18),

          Wrap(
            spacing: 8,
            runSpacing: 8,

            children: _quickAmounts.map((amount) {
              final selected = state.amount == amount;

              return ChoiceChip(
                label: Text(
                  amount.toString(),

                  style: TextStyle(
                    color: selected ? AppColors.cyan : AppColors.white,

                    fontWeight: FontWeight.w500,
                  ),
                ),

                selected: selected,
                showCheckmark: false,

                backgroundColor: AppColors.surfaceLight,

                selectedColor: AppColors.cyan.withValues(alpha: 0.15),

                side: BorderSide(
                  color: selected ? AppColors.cyan : AppColors.glassBorder,
                ),

                onSelected: _openingCheckout || state.hasPending
                    ? null
                    : (_) => _selectQuickAmount(amount),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(AddMoneyState state) {
    final balance = state.balance;

    final visible = widget.isBalanceVisible && balance != null;

    final currentText = !widget.isBalanceVisible || balance == null
        ? '••••••'
        : 'PKR ${balance.toStringAsFixed(2)}';

    final estimated = state.isValidAmount && balance != null
        ? balance + state.amount
        : null;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text(
            'Summary',

            style: TextStyle(
              color: AppColors.white,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 16),

          _summaryRow('Current Balance', currentText),

          const SizedBox(height: 12),

          _summaryRow(
            'Amount',

            state.isValidAmount
                ? '+ PKR ${state.amount.toStringAsFixed(2)}'
                : '—',

            color: AppColors.cyan,
          ),

          const Divider(height: 28, color: AppColors.glassBorder),

          _summaryRow(
            'Estimated Balance',

            !visible
                ? '••••••'
                : estimated == null
                ? '—'
                : 'PKR ${estimated.toStringAsFixed(2)}',

            color: AppColors.cyan,
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    Color color = AppColors.white,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,

            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),

        const SizedBox(width: 12),

        Flexible(
          child: Text(
            value,

            textAlign: TextAlign.end,

            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildError(AddMoneyState state) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: AppColors.error,
              size: 44,
            ),

            const SizedBox(height: 14),

            Text(
              state.errorMessage ?? 'Unable to load account.',

              textAlign: TextAlign.center,

              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
              ),
            ),

            const SizedBox(height: 20),

            GradientButton(onPressed: _retry, child: const Text('Try Again')),
          ],
        ),
      ),
    );
  }
}
