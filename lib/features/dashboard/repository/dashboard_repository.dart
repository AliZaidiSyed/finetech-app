import '../../accounts/repository/account_repository.dart';

import '../../transactions/repository/transaction_repository.dart';

import '../models/dashboard_data.dart';

class DashboardRepository {
  final AccountRepository _accountRepository;

  final TransactionRepository _transactionRepository;

  const DashboardRepository(
    this._accountRepository,
    this._transactionRepository,
  );

  String? get currentUserId => _transactionRepository.currentUserId;

  void _verifyUser(String userId) {
    if (userId.isEmpty || currentUserId != userId) {
      throw StateError('User is not authenticated.');
    }
  }

  Future<DashboardData> getDashboardData({required String userId}) async {
    _verifyUser(userId);

    final account = await _accountRepository.getOrCreateAccount(userId);

    _verifyUser(userId);

    List<DashboardTransaction> recentTransactions = [];

    String? recentTransactionsError;

    try {
      final transactions = await _transactionRepository.getRecentTransactions(
        userId: userId,
        limit: 4,
      );

      _verifyUser(userId);

      recentTransactions = transactions.map((transaction) {
        return DashboardTransaction(
          id: transaction.id,
          title: transaction.title,
          date: transaction.createdAt.toLocal(),
          amount: transaction.amount.toDouble(),
          isCredit: transaction.isCredit,
        );
      }).toList();
    } on TransactionException catch (e) {
      _verifyUser(userId);

      recentTransactionsError = e.message;
    }

    _verifyUser(userId);

    return DashboardData(
      balance: account.balance,
      currency: account.currency,
      accountNumber: account.accountNumber,
      recentTransactions: List.unmodifiable(recentTransactions),
      recentTransactionsError: recentTransactionsError,
    );
  }
}
