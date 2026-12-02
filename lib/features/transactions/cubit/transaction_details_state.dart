import 'package:equatable/equatable.dart';

import '../models/transaction_model.dart';

enum TransactionDetailsStatus { initial, loading, success, failure }

class TransactionDetailsState extends Equatable {
  final TransactionDetailsStatus status;

  final TransactionModel? transaction;

  final String? errorMessage;

  const TransactionDetailsState({
    this.status = TransactionDetailsStatus.initial,
    this.transaction,
    this.errorMessage,
  });

  bool get isLoading => status == TransactionDetailsStatus.loading;

  bool get canGenerateReceipt =>
      status == TransactionDetailsStatus.success &&
      transaction != null &&
      transaction!.isCompleted &&
      !transaction!.isTopUp;

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [status, transaction, errorMessage];
}
