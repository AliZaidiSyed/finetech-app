import 'package:equatable/equatable.dart';

class DashboardTransaction extends Equatable {
  final String id;
  final String title;
  final DateTime date;
  final double amount;
  final bool isCredit;

  const DashboardTransaction({
    required this.id,
    required this.title,
    required this.date,
    required this.amount,
    required this.isCredit,
  });

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [id, title, date, amount, isCredit];
}

class DashboardData extends Equatable {
  final double balance;

  final String currency;

  final String accountNumber;

  final List<DashboardTransaction> recentTransactions;

  final String? recentTransactionsError;

  const DashboardData({
    required this.balance,
    required this.currency,
    required this.accountNumber,
    required this.recentTransactions,
    this.recentTransactionsError,
  });

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [
    balance,
    currency,
    accountNumber,
    recentTransactions,
    recentTransactionsError,
  ];
}
