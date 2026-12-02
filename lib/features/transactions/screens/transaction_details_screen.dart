import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/transaction_details_cubit.dart';
import '../cubit/transaction_details_state.dart';

import '../models/transaction_model.dart';

import 'transaction_receipt_screen.dart';

class TransactionDetailsScreen extends StatelessWidget {
  final String userId;

  final String transactionId;

  const TransactionDetailsScreen({
    super.key,
    required this.userId,
    required this.transactionId,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<TransactionDetailsCubit>(
      create: (_) =>
          getIt<TransactionDetailsCubit>()
            ..loadTransaction(userId: userId, transactionId: transactionId),

      child: TransactionDetailsView(
        userId: userId,
        transactionId: transactionId,
      ),
    );
  }
}

class TransactionDetailsView extends StatefulWidget {
  final String userId;

  final String transactionId;

  const TransactionDetailsView({
    super.key,
    required this.userId,
    required this.transactionId,
  });

  @override
  State<TransactionDetailsView> createState() => _TransactionDetailsViewState();
}

class _TransactionDetailsViewState extends State<TransactionDetailsView> {
  bool _openingReceipt = false;

  Future<void> _reload() =>
      context.read<TransactionDetailsCubit>().loadTransaction(
        userId: widget.userId,
        transactionId: widget.transactionId,
      );

  Future<void> _copyReference(TransactionModel transaction) async {
    final cubit = context.read<TransactionDetailsCubit>();

    if (!cubit.ownsSession(widget.userId)) {
      return;
    }

    try {
      await Clipboard.setData(ClipboardData(text: transaction.transferId));

      if (!mounted) return;

      if (!cubit.ownsSession(widget.userId)) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaction reference copied.')),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to copy reference.')),
      );
    }
  }

  Future<void> _openReceipt() async {
    if (_openingReceipt) return;

    final cubit = context.read<TransactionDetailsCubit>();

    if (!cubit.ownsSession(widget.userId) || !cubit.state.canGenerateReceipt) {
      return;
    }

    setState(() {
      _openingReceipt = true;
    });

    try {
      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(
          builder: (_) => TransactionReceiptScreen(
            userId: widget.userId,
            transactionId: widget.transactionId,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _openingReceipt = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Virtual Transaction Details'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: Center(
          child: SizedBox(
            width: 720,
            height: double.infinity,
            child: SafeArea(
              child:
                  BlocBuilder<TransactionDetailsCubit, TransactionDetailsState>(
                    builder: (context, state) {
                      if (state.status == TransactionDetailsStatus.initial ||
                          state.isLoading) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.cyan,
                          ),
                        );
                      }

                      final transaction = state.transaction;

                      final cubit = context.read<TransactionDetailsCubit>();

                      if (state.status == TransactionDetailsStatus.failure ||
                          transaction == null ||
                          !cubit.ownsSession(widget.userId)) {
                        return _buildError(
                          state.errorMessage ??
                              'Unable to access this transaction.',
                        );
                      }

                      return RefreshIndicator(
                        onRefresh: _reload,
                        color: AppColors.cyan,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(20),
                          children: [
                            _buildAmountCard(transaction),

                            const SizedBox(height: 24),

                            _buildTransactionInformation(transaction),

                            const SizedBox(height: 24),

                            if (!transaction.isTopUp)
                              _buildReceiptButton(state.canGenerateReceipt),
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

  Widget _buildAmountCard(TransactionModel transaction) {
    final amountColor = transaction.isCredit
        ? AppColors.success
        : AppColors.white;

    final iconColor = transaction.isCredit ? AppColors.success : AppColors.cyan;

    final statusColor = transaction.isCompleted
        ? AppColors.success
        : AppColors.warning;

    final amount = NumberFormat.decimalPattern('en_US')
        .format(transaction.amount);

    return Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              transaction.isCredit
                  ? Icons.south_west_rounded
                  : Icons.north_east_rounded,

              color: iconColor,
              size: 36,
            ),
          ),

          const SizedBox(height: 18),

          Text(
            transaction.title,

            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
            ),
          ),

          const SizedBox(height: 10),

          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${transaction.isCredit ? '+' : '-'} '
              '${transaction.currency} $amount',

              style: TextStyle(
                color: amountColor,
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  transaction.isCompleted
                      ? Icons.check_circle_outline
                      : Icons.info_outline,

                  color: statusColor,
                  size: 16,
                ),

                const SizedBox(width: 6),

                Text(
                  transaction.isCompleted ? 'Completed' : transaction.status,

                  style: TextStyle(
                    color: statusColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionInformation(TransactionModel transaction) {
    final date = DateFormat(
      'dd MMM yyyy, hh:mm a',
      'en_US',
    ).format(transaction.createdAt.toLocal());

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Transaction Information',

            style: TextStyle(
              color: AppColors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 20),

          const Text(
            'Transaction Reference',

            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),

          const SizedBox(height: 6),

          Row(
            children: [
              Expanded(
                child: Text(
                  transaction.transferId,

                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),

              IconButton(
                tooltip: 'Copy reference',
                onPressed: () => _copyReference(transaction),
                icon: const Icon(
                  Icons.copy_rounded,

                  color: AppColors.cyan,
                  size: 19,
                ),
              ),
            ],
          ),

          const Divider(color: AppColors.glassBorder),

          _detailRow(
            'Transaction Type',

            transaction.isTopUp
                ? 'Credit (Added)'
                : transaction.isCredit
                ? 'Credit (Received)'
                : 'Debit (Sent)',
          ),

          _detailRow('Payment Method', transaction.paymentMethod),

          if (transaction.isTopUp) _detailRow('Funds', 'Virtual funds'),

          _detailRow('Currency', transaction.currency),

          _detailRow('Date & Time (Local)', date),

          _detailRow(
            'Status',

            transaction.isCompleted ? 'Completed' : transaction.status,
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label,

                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Text(
                  value,

                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),

        const Divider(color: AppColors.glassBorder, height: 1),
      ],
    );
  }

  Widget _buildReceiptButton(bool canGenerate) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppGradients.primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ElevatedButton.icon(
        onPressed: canGenerate && !_openingReceipt ? _openReceipt : null,
        icon: const Icon(Icons.picture_as_pdf_outlined),
        label: const Text('Generate PDF Receipt'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.white,
          shadowColor: Colors.transparent,
          disabledBackgroundColor: AppColors.surfaceLight,
          disabledForegroundColor: AppColors.textMuted,
          minimumSize: const Size(double.infinity, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,

              color: AppColors.warning,
              size: 44,
            ),

            const SizedBox(height: 16),

            Text(
              message,

              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),

            const SizedBox(height: 12),

            TextButton(
              onPressed: _reload,
              child: const Text(
                'Retry',

                style: TextStyle(color: AppColors.cyan),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
