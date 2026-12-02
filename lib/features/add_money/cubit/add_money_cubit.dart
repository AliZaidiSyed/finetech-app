import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/add_money_model.dart';
import '../repository/add_money_repository.dart';
import 'add_money_state.dart';

class AddMoneyCubit extends Cubit<AddMoneyState> {
  final AddMoneyRepository _repository;

  String? _activeUserId;

  int _requestVersion = 0;

  bool _isClosing = false;

  late final StreamSubscription<String?> _authSubscription;

  AddMoneyCubit(this._repository) : super(const AddMoneyState()) {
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

    emit(
      const AddMoneyState(
        status: AddMoneyStatus.failure,
        errorMessage: 'Your session has changed. Please login again.',
      ),
    );
  }

  bool ownsSession(String userId) {
    return !isClosed &&
        !_isClosing &&
        userId.isNotEmpty &&
        _activeUserId == userId &&
        _repository.currentUserId == userId;
  }

  bool _canApplyResponse(int version, String userId) {
    return ownsSession(userId) && version == _requestVersion;
  }

  // Load existing account balance.
  Future<void> loadAccount(String userId) async {
    if (isClosed || _isClosing) return;

    if (userId.isEmpty || _repository.currentUserId != userId) {
      _clearSession();
      return;
    }

    if (state.isLoading && _activeUserId == userId) {
      return;
    }

    final version = ++_requestVersion;

    _activeUserId = userId;

    emit(const AddMoneyState(status: AddMoneyStatus.loading));

    try {
      final account = await _repository.getAccount(userId);

      final pending = await _repository.loadPending(userId);

      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        AddMoneyState(
          status: AddMoneyStatus.ready,
          account: account,
          form: AddMoneyModel(amount: pending?.amount ?? 0),
          hasPending: pending != null,
        ),
      );
    } on AddMoneyException catch (e) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        AddMoneyState(status: AddMoneyStatus.failure, errorMessage: e.message),
      );
    } catch (_) {
      if (!_canApplyResponse(version, userId)) {
        return;
      }

      emit(
        const AddMoneyState(
          status: AddMoneyStatus.failure,
          errorMessage: 'Unable to load account.',
        ),
      );
    }
  }

  bool _canEdit() {
    if (isClosed || _isClosing) return false;

    final userId = _activeUserId;

    if (userId == null || !ownsSession(userId)) {
      _clearSession();
      return false;
    }

    return state.isReady && !state.hasPending;
  }

  // Update entered amount.
  void updateAmount(String value) {
    if (!_canEdit()) return;

    final input = value.trim();

    final amount = RegExp(r'^[0-9]+$').hasMatch(input)
        ? int.tryParse(input) ?? 0
        : 0;

    emit(state.copyWith(form: state.form.copyWith(amount: amount)));
  }

  // Select predefined amount.
  void selectQuickAmount(int amount) {
    if (!_canEdit()) return;

    if (amount < AddMoneyModel.minAmount || amount > AddMoneyModel.maxAmount) {
      return;
    }

    emit(state.copyWith(form: state.form.copyWith(amount: amount)));
  }

  void resetForm() {
    if (!_canEdit()) return;

    emit(state.copyWith(form: const AddMoneyModel()));
  }

  Future<void> refreshAccount() async {
    if (isClosed || _isClosing || state.isLoading) {
      return;
    }

    final userId = _activeUserId;

    if (userId == null || !ownsSession(userId)) {
      _clearSession();
      return;
    }

    await loadAccount(userId);
  }

  Future<PendingTopUp> prepareTopUp(String userId) async {
    if (!ownsSession(userId) || !state.canContinue) {
      throw const AddMoneyException('Invalid top-up session.');
    }

    return _repository.prepareTopUp(
      userId,
      state.amount,
      expectPending: state.hasPending,
    );
  }

  Future<TopUpResult> submitTopUp(String userId, PendingTopUp pending) async {
    if (!ownsSession(userId)) {
      throw const AddMoneyException('Please login again.');
    }

    final result = await _repository.submitTopUp(uid: userId, pending: pending);

    if (!ownsSession(userId)) {
      throw const AddMoneyException('Your login session has changed.');
    }

    return result;
  }

  Future<void> acknowledgeTopUp(String userId, TopUpResult result) async {
    if (!ownsSession(userId)) return;

    await _repository.acknowledgeTopUp(userId, result);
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
