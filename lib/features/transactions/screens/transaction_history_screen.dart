import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/di/injection.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_gradients.dart';

import '../cubit/transaction_cubit.dart';
import '../cubit/transaction_state.dart';

import '../models/transaction_model.dart';
import '../repository/transaction_repository.dart';

import '../widgets/transaction_filter.dart';
import '../widgets/transaction_tile.dart';

import 'transaction_details_screen.dart';

class TransactionHistoryScreen extends StatelessWidget {
  final String userId;

  const TransactionHistoryScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<TransactionCubit>(
      create: (_) => getIt<TransactionCubit>()..loadTransactions(userId),
      child: TransactionHistoryView(userId: userId),
    );
  }
}

class TransactionHistoryView extends StatefulWidget {
  final String userId;

  const TransactionHistoryView({super.key, required this.userId});

  @override
  State<TransactionHistoryView> createState() => _TransactionHistoryViewState();
}

class _TransactionHistoryViewState extends State<TransactionHistoryView> {
  final _searchController = TextEditingController();

  String _searchQuery = '';

  bool _openingDetails = false;

  TransactionDirectionFilter _direction = TransactionDirectionFilter.all;

  TransactionPaymentFilter _payment = TransactionPaymentFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<TransactionModel> _filterTransactions(
    List<TransactionModel> transactions,
  ) {
    final query = _searchQuery.trim().toLowerCase();

    return transactions.where((transaction) {
      if (_direction == TransactionDirectionFilter.received &&
          !transaction.isCredit) {
        return false;
      }

      if (_direction == TransactionDirectionFilter.sent &&
          !transaction.isDebit) {
        return false;
      }

      if (_payment == TransactionPaymentFilter.qrPayment &&
          !transaction.isQrPayment) {
        return false;
      }

      if (_payment == TransactionPaymentFilter.topUp && !transaction.isTopUp) {
        return false;
      }

      if (_payment == TransactionPaymentFilter.bankTransfer &&
          (transaction.isQrPayment || transaction.isTopUp)) {
        return false;
      }

      if (query.isEmpty) return true;

      final formattedAmount = NumberFormat.decimalPattern('en_US')
          .format(transaction.amount);

      final formattedDate = DateFormat(
        'dd MMM yyyy, hh:mm a',
        'en_US',
      ).format(transaction.createdAt.toLocal());

      final searchableValues = [
        transaction.title,
        transaction.transferId,
        transaction.paymentMethod,
        transaction.type,
        transaction.status,
        transaction.currency,
        transaction.amount.toString(),
        formattedAmount,
        formattedDate,
      ];

      return searchableValues.any(
        (value) => value.toLowerCase().contains(query),
      );
    }).toList();
  }

  bool get _hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _direction != TransactionDirectionFilter.all ||
      _payment != TransactionPaymentFilter.all;

  void _clearFilters() {
    _searchController.clear();

    FocusScope.of(context).unfocus();

    setState(() {
      _searchQuery = '';

      _direction = TransactionDirectionFilter.all;

      _payment = TransactionPaymentFilter.all;
    });
  }

  Future<void> _refresh() =>
      context.read<TransactionCubit>().loadTransactions(widget.userId);

  Future<void> _openTransactionDetails(TransactionModel transaction) async {
    if (_openingDetails) return;

    final repository = getIt<TransactionRepository>();

    if (repository.currentUserId != widget.userId) {
      return;
    }

    _openingDetails = true;

    FocusScope.of(context).unfocus();

    try {
      await Navigator.push<void>(
        context,

        MaterialPageRoute<void>(
          builder: (_) => TransactionDetailsScreen(
            userId: widget.userId,
            transactionId: transaction.id,
          ),
        ),
      );
    } finally {
      _openingDetails = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Transaction History',

          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
        actions: [
          BlocBuilder<TransactionCubit, TransactionState>(
            builder: (context, state) {
              return IconButton(
                tooltip: 'Refresh history',
                onPressed: state.isLoading ? null : _refresh,
                icon: const Icon(Icons.refresh_rounded, color: AppColors.cyan),
              );
            },
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: Center(
          child: SizedBox(
            width: 720,
            height: double.infinity,
            child: SafeArea(
              child: BlocBuilder<TransactionCubit, TransactionState>(
                builder: (context, state) {
                  final transactions = _filterTransactions(state.transactions);

                  return RefreshIndicator(
                    color: AppColors.cyan,
                    backgroundColor: AppColors.surface,
                    onRefresh: _refresh,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),

                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,

                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      itemCount: transactions.length + 2,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return _buildHeader(state, transactions.length);
                        }

                        if (index <= transactions.length) {
                          final transaction = transactions[index - 1];

                          return TransactionTile(
                            key: ValueKey(transaction.id),
                            transaction: transaction,
                            onTap: () => _openTransactionDetails(transaction),
                          );
                        }

                        return _buildFooter(state, transactions.isEmpty);
                      },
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

  Widget _buildHeader(TransactionState state, int visibleCount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your Activity',

          style: TextStyle(
            color: AppColors.white,
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'View your transaction history and receipts.',

          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),

        const SizedBox(height: 24),

        TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() {
              _searchQuery = value;
            });
          },
          style: const TextStyle(color: AppColors.white, fontSize: 14),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search reference, date or amount',
            hintStyle: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
            ),
            prefixIcon: const Icon(Icons.search_rounded, color: AppColors.cyan),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();

                      setState(() {
                        _searchQuery = '';
                      });
                    },
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                  )
                : null,

            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.glassBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.glassBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.cyan, width: 1.2),
            ),
          ),
        ),

        const SizedBox(height: 22),

        TransactionFilter(
          direction: _direction,
          payment: _payment,
          onDirectionChanged: (value) {
            setState(() {
              _direction = value;
            });
          },
          onPaymentChanged: (value) {
            setState(() {
              _payment = value;
            });
          },
        ),

        const SizedBox(height: 20),

        const Divider(color: AppColors.glassBorder),

        Row(
          children: [
            Expanded(
              child: Text(
                '$visibleCount transactions shown',

                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),

            if (_hasActiveFilters)
              TextButton(
                onPressed: _clearFilters,
                child: const Text(
                  'Clear Filters',

                  style: TextStyle(color: AppColors.cyan, fontSize: 12),
                ),
              ),
          ],
        ),

        if (state.hasMore) ...[
          const SizedBox(height: 4),

          Text(
            'Searching ${state.loadedCount} loaded '
            'transactions. Load more to include older records.',

            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
              height: 1.5,
            ),
          ),
        ],

        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildFooter(TransactionState state, bool noVisibleTransactions) {
    if (state.status == TransactionStatus.initial || state.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 55),
        child: Center(child: CircularProgressIndicator(color: AppColors.cyan)),
      );
    }

    if (state.status == TransactionStatus.failure) {
      return _buildEmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Unable to load history',

        message:
            state.errorMessage ?? 'Please check your connection and try again.',

        actionLabel: 'Retry',
        onAction: _refresh,
      );
    }

    return Column(
      children: [
        if (noVisibleTransactions)
          _buildEmptyState(
            icon: _hasActiveFilters
                ? Icons.search_off_rounded
                : Icons.receipt_long_outlined,

            title: _hasActiveFilters
                ? 'No matching transactions'
                : 'No transactions yet',

            message: _hasActiveFilters
                ? state.hasMore
                      ? 'No matches in the loaded records. '
                            'Load more or change your filters.'
                      : 'Try another search or change your filters.'
                : 'Your completed transfers and QR payments '
                      'will appear here.',

            actionLabel: _hasActiveFilters ? 'Clear Filters' : null,
            onAction: _hasActiveFilters ? _clearFilters : null,
          ),

        if (state.errorMessage != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              state.errorMessage!,

              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ),

        if (state.isLoadingMore)
          const Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(color: AppColors.cyan),
          )
        else if (state.canLoadMore)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: OutlinedButton.icon(
              onPressed: () {
                context.read<TransactionCubit>().loadMoreTransactions();
              },
              icon: const Icon(Icons.expand_more_rounded),
              label: const Text('Load More Transactions'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.cyan,
                side: const BorderSide(color: AppColors.cyan),
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          )
        else if (state.transactions.isNotEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'All available transactions loaded',

              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: AppColors.cyan.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.cyan, size: 34),
          ),

          const SizedBox(height: 18),

          Text(
            title,

            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            message,

            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),

          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),

            TextButton(
              onPressed: onAction,
              child: Text(
                actionLabel,

                style: const TextStyle(color: AppColors.cyan),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
