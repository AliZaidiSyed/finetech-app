import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../repository/transaction_repository.dart';

import 'transaction_details_state.dart';

class TransactionDetailsCubit extends Cubit<TransactionDetailsState> {
  final TransactionRepository _repository;

  String? _activeUserId;

  int _requestVersion = 0;

  bool _isClosing = false;

  late final StreamSubscription<String?> _authSubscription;

  TransactionDetailsCubit(this._repository)
    : super(const TransactionDetailsState()) {
    _authSubscription = _repository.authUserIds.listen(
      _onAuthChanged,

      onError: (Object _) {
        _clearSession();
      },
    );
  }

  bool ownsSession(String userId) =>
      !isClosed &&
      !_isClosing &&
      userId.isNotEmpty &&
      _activeUserId == userId &&
      _repository.currentUserId == userId;

  void _onAuthChanged(String? userId) {
    if (isClosed || _isClosing) return;

    if (_activeUserId != null && userId != _activeUserId) {
      _clearSession();
    }
  }

  void _clearSession() {
    if (isClosed || _isClosing) return;

    _requestVersion++;

    _activeUserId = null;

    emit(
      const TransactionDetailsState(
        status: TransactionDetailsStatus.failure,
        errorMessage: 'Your session has changed. Please login again.',
      ),
    );
  }

  bool _canApplyResponse(String userId, int version) =>
      ownsSession(userId) && version == _requestVersion;

  Future<void> loadTransaction({
    required String userId,
    required String transactionId,
  }) async {
    if (isClosed || _isClosing) return;

    if (userId.isEmpty || _repository.currentUserId != userId) {
      _clearSession();
      return;
    }

    _activeUserId = userId;

    final version = ++_requestVersion;

    emit(
      const TransactionDetailsState(status: TransactionDetailsStatus.loading),
    );

    try {
      final transaction = await _repository.getTransactionById(
        userId: userId,
        transactionId: transactionId,
      );

      if (!_canApplyResponse(userId, version)) {
        return;
      }

      emit(
        TransactionDetailsState(
          status: TransactionDetailsStatus.success,
          transaction: transaction,
        ),
      );
    } on TransactionException catch (e) {
      if (!_canApplyResponse(userId, version)) {
        return;
      }

      emit(
        TransactionDetailsState(
          status: TransactionDetailsStatus.failure,
          errorMessage: e.message,
        ),
      );
    } catch (_) {
      if (!_canApplyResponse(userId, version)) {
        return;
      }

      emit(
        const TransactionDetailsState(
          status: TransactionDetailsStatus.failure,
          errorMessage: 'Unable to load transaction details.',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    _isClosing = true;

    _requestVersion++;

    _activeUserId = null;

    await _authSubscription.cancel();

    return super.close();
  }
}
