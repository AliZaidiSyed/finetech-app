import 'package:equatable/equatable.dart';

import '../models/transaction_model.dart';

enum TransactionStatus { initial, loading, success, failure }

class TransactionState extends Equatable {
  final TransactionStatus status;

  final List<TransactionModel> transactions;

  final bool isLoadingMore;

  final bool hasMore;

  final String? errorMessage;

  const TransactionState({
    this.status = TransactionStatus.initial,
    this.transactions = const [],
    this.isLoadingMore = false,
    this.hasMore = false,
    this.errorMessage,
  });

  bool get isLoading => status == TransactionStatus.loading;

  bool get isEmpty =>
      status == TransactionStatus.success && transactions.isEmpty;

  bool get canLoadMore =>
      status == TransactionStatus.success && !isLoadingMore && hasMore;

  int get loadedCount => transactions.length;

  List<TransactionModel> get creditTransactions => List.unmodifiable(
    transactions.where((transaction) => transaction.isCredit),
  );

  List<TransactionModel> get debitTransactions => List.unmodifiable(
    transactions.where((transaction) => transaction.isDebit),
  );

  TransactionState copyWith({
    TransactionStatus? status,
    List<TransactionModel>? transactions,
    bool? isLoadingMore,
    bool? hasMore,
    String? errorMessage,
  }) {
    return TransactionState(
      status: status ?? this.status,
      transactions: transactions == null
          ? this.transactions
          : List.unmodifiable(transactions),

      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      errorMessage: errorMessage,
    );
  }

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [
    status,
    transactions,
    isLoadingMore,
    hasMore,
    errorMessage,
  ];
}
