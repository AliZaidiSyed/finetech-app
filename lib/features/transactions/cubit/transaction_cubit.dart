import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/transaction_model.dart';
import '../repository/transaction_repository.dart';

import 'transaction_state.dart';

class TransactionCubit extends Cubit<TransactionState> {
  final TransactionRepository _repository;

  static const int _pageSize = 20;

  String? _activeUserId;

  DocumentSnapshot<Map<String, dynamic>>? _lastDocument;

  int _requestVersion = 0;

  bool _isClosing = false;

  late final StreamSubscription<String?> _authSubscription;

  TransactionCubit(this._repository) : super(const TransactionState()) {
    _authSubscription = _repository.authUserIds.listen(
      _onAuthChanged,
      onError: (Object _) {
        _clearSession();
      },
    );
  }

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
    _lastDocument = null;

    emit(
      const TransactionState(
        status: TransactionStatus.failure,
        errorMessage: 'Your session has changed. Please login again.',
      ),
    );
  }

  bool _canApplyResponse(int version, String userId) =>
      !isClosed &&
      !_isClosing &&
      version == _requestVersion &&
      _activeUserId == userId &&
      _repository.currentUserId == userId;

  Future<void> loadTransactions(String userId) async {
    if (isClosed || _isClosing) return;

    if (userId.isEmpty || _repository.currentUserId != userId) {
      _clearSession();
      return;
    }

    final version = ++_requestVersion;

    _activeUserId = userId;

    _lastDocument = null;

    emit(const TransactionState(status: TransactionStatus.loading));

    try {
      final page = await _repository.getTransactions(
        userId: userId,
        pageSize: _pageSize,
      );

      if (!_canApplyResponse(version, userId)) {
        return;
      }

      _lastDocument = page.lastDocument;

      emit(
        TransactionState(
          status: TransactionStatus.success,
          transactions: page.transactions,
          hasMore: page.hasMore,
        ),
      );
    } on TransactionException catch (e) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        TransactionState(
          status: TransactionStatus.failure,
          errorMessage: e.message,
        ),
      );
    } catch (_) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        const TransactionState(
          status: TransactionStatus.failure,

          errorMessage:
              'Unable to load transactions. '
              'Please try again.',
        ),
      );
    }
  }

  Future<void> refreshTransactions() async {
    if (isClosed || _isClosing) return;

    final userId = _activeUserId;

    if (userId == null || _repository.currentUserId != userId) {
      _clearSession();
      return;
    }

    await loadTransactions(userId);
  }

  Future<void> loadMoreTransactions() async {
    if (isClosed || _isClosing || !state.canLoadMore) {
      return;
    }

    final userId = _activeUserId;

    final cursor = _lastDocument;

    if (userId == null || _repository.currentUserId != userId) {
      _clearSession();
      return;
    }

    if (cursor == null) return;

    final version = _requestVersion;

    emit(state.copyWith(isLoadingMore: true));

    try {
      final page = await _repository.getTransactions(
        userId: userId,
        pageSize: _pageSize,
        lastDocument: cursor,
      );

      if (!_canApplyResponse(version, userId)) {
        return;
      }

      final uniqueTransactions = <String, TransactionModel>{
        for (final transaction in state.transactions)
          transaction.id: transaction,

        for (final transaction in page.transactions)
          transaction.id: transaction,
      };

      final updatedTransactions = uniqueTransactions.values.toList();

      updatedTransactions.sort((first, second) {
        final byDate = second.createdAt.compareTo(first.createdAt);

        if (byDate != 0) return byDate;

        return second.id.compareTo(first.id);
      });

      _lastDocument = page.lastDocument ?? cursor;

      emit(
        state.copyWith(
          status: TransactionStatus.success,
          transactions: updatedTransactions,
          isLoadingMore: false,
          hasMore: page.hasMore,
        ),
      );
    } on TransactionException catch (e) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(state.copyWith(isLoadingMore: false, errorMessage: e.message));
    } catch (_) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        state.copyWith(
          isLoadingMore: false,

          errorMessage:
              'Unable to load more transactions. '
              'Please try again.',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    _isClosing = true;

    _requestVersion++;

    _activeUserId = null;

    _lastDocument = null;

    await _authSubscription.cancel();

    return super.close();
  }
}
