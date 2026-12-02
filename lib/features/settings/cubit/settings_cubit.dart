import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../transaction_pin/repository/pin_repository.dart';

import '../repository/settings_repository.dart';

import 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  final SettingsRepository _repository;

  String? _activeUserId;

  int _requestVersion = 0;

  bool _isClosing = false;

  late final StreamSubscription<String?> _authSubscription;

  SettingsCubit(this._repository) : super(const SettingsState()) {
    _authSubscription = _repository.authUserIds.listen(
      (userId) {
        if (_activeUserId != null && userId != _activeUserId) {
          _clearSession();
        }
      },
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

  void _clearSession() {
    if (isClosed || _isClosing) return;

    _requestVersion++;

    _activeUserId = null;

    emit(
      const SettingsState(
        errorMessage: 'Your session has changed. Please login again.',
      ),
    );
  }

  bool _canApplyResponse(int version, String userId) =>
      ownsSession(userId) && version == _requestVersion;

  Future<void> loadPreferences(String userId) async {
    if (isClosed || _isClosing || state.isBusy) {
      return;
    }

    if (userId.isEmpty || _repository.currentUserId != userId) {
      _clearSession();
      return;
    }

    _activeUserId = userId;

    await _runOperation<bool>(
      status: SettingsStatus.loading,
      operation: (_) => _repository.getHideBalance(),
      preferenceFromResult: (value) => value,
    );
  }

  Future<void> setHideBalance(bool value) async {
    if (isClosed || state.isBusy || state.hideBalance == value) {
      return;
    }

    await _runOperation<bool>(
      status: SettingsStatus.savingPreference,
      operation: (_) async {
        await _repository.setHideBalance(value);

        return value;
      },
      preferenceFromResult: (value) => value,
    );
  }

  Future<TransactionPinStatus?> checkPinStatus() =>
      _runOperation<TransactionPinStatus>(
        status: SettingsStatus.checkingPin,
        operation: (userId) => _repository.getPinStatus(userId),
      );

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final result = await _runOperation<bool>(
      status: SettingsStatus.changingPassword,
      operation: (userId) async {
        await _repository.changePassword(
          userId: userId,
          currentPassword: currentPassword,
          newPassword: newPassword,
          confirmPassword: confirmPassword,
        );

        return true;
      },
    );

    return result == true;
  }

  Future<T?> _runOperation<T>({
    required SettingsStatus status,

    required Future<T> Function(String userId) operation,

    bool Function(T value)? preferenceFromResult,
  }) async {
    if (isClosed || _isClosing || state.isBusy) {
      return null;
    }

    final userId = _activeUserId;

    if (userId == null || !ownsSession(userId)) {
      _clearSession();
      return null;
    }

    final version = ++_requestVersion;

    emit(state.copyWith(status: status));

    try {
      final result = await operation(userId);

      if (!_canApplyResponse(version, userId)) {
        return null;
      }

      emit(
        state.copyWith(
          status: SettingsStatus.idle,
          hideBalance: preferenceFromResult?.call(result),
        ),
      );

      return result;
    } on SettingsException catch (e) {
      if (!_canApplyResponse(version, userId)) {
        return null;
      }

      emit(
        state.copyWith(status: SettingsStatus.idle, errorMessage: e.message),
      );

      return null;
    } catch (_) {
      if (!_canApplyResponse(version, userId)) {
        return null;
      }

      emit(
        state.copyWith(
          status: SettingsStatus.idle,

          errorMessage:
              'Unable to complete the request. '
              'Please try again.',
        ),
      );

      return null;
    }
  }

  void clearError() {
    if (isClosed || _isClosing || state.isBusy || state.errorMessage == null) {
      return;
    }

    emit(state.copyWith());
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
