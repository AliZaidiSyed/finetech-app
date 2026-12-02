import 'package:flutter_bloc/flutter_bloc.dart';

import '../repository/pin_repository.dart';
import 'pin_state.dart';

class PinCubit extends Cubit<PinState> {
  final PinRepository _repository;

  PinCubit(this._repository) : super(const PinState());

  bool _isValidPin(String pin) => RegExp(r'^[0-9]{6}$').hasMatch(pin);

  void _safeEmit(PinState newState) {
    if (!isClosed) {
      emit(newState);
    }
  }

  Future<void> loadPinStatus() async {
    if (isClosed || state.status == PinStatus.loading) {
      return;
    }

    emit(state.copyWith(status: PinStatus.loading, message: ''));

    try {
      final result = await _repository.getPinStatus();

      _safeEmit(
        state.copyWith(
          status: PinStatus.ready,
          hasPin: result.hasPin,
          isLocked: result.isLocked,
          lockedUntil: result.lockedUntil,
          message: '',
        ),
      );
    } on PinException catch (e) {
      _safeEmit(PinState(status: PinStatus.failure, message: e.message));
    } catch (_) {
      _safeEmit(
        const PinState(
          status: PinStatus.failure,
          message: 'Unable to load PIN status.',
        ),
      );
    }
  }

  Future<void> createPin({
    required String pin,
    required String confirmPin,
    required String password,
  }) async {
    if (isClosed || state.status == PinStatus.loading) {
      return;
    }

    if (!_isValidPin(pin)) {
      emit(
        state.copyWith(
          status: PinStatus.failure,
          message: 'Enter a valid 6-digit PIN.',
        ),
      );
      return;
    }

    if (pin != confirmPin) {
      emit(
        state.copyWith(
          status: PinStatus.failure,
          message: 'PINs do not match.',
        ),
      );
      return;
    }

    if (password.isEmpty) {
      emit(
        state.copyWith(
          status: PinStatus.failure,
          message: 'Enter your account password.',
        ),
      );
      return;
    }

    emit(state.copyWith(status: PinStatus.loading, message: ''));

    try {
      await _repository.createPin(
        pin: pin,
        confirmPin: confirmPin,
        password: password,
      );

      _safeEmit(
        state.copyWith(
          status: PinStatus.success,
          hasPin: true,
          isLocked: false,
          lockedUntil: 0,
          message: 'Transaction PIN created successfully.',
        ),
      );
    } on PinException catch (e) {
      _safeEmit(state.copyWith(status: PinStatus.failure, message: e.message));
    } catch (_) {
      _safeEmit(
        state.copyWith(
          status: PinStatus.failure,
          message: 'Unable to confirm PIN creation.',
        ),
      );
    }
  }

  Future<void> changePin({
    required String oldPin,
    required String newPin,
    required String confirmPin,
    required String password,
  }) async {
    if (isClosed || state.status == PinStatus.loading) {
      return;
    }

    if (!_isValidPin(oldPin) || !_isValidPin(newPin)) {
      emit(
        state.copyWith(
          status: PinStatus.failure,
          message: 'Enter valid 6-digit PINs.',
        ),
      );
      return;
    }

    if (oldPin == newPin) {
      emit(
        state.copyWith(
          status: PinStatus.failure,
          message: 'Choose a different new PIN.',
        ),
      );
      return;
    }

    if (newPin != confirmPin) {
      emit(
        state.copyWith(
          status: PinStatus.failure,
          message: 'New PINs do not match.',
        ),
      );
      return;
    }

    if (password.isEmpty) {
      emit(
        state.copyWith(
          status: PinStatus.failure,
          message: 'Enter your account password.',
        ),
      );
      return;
    }

    emit(state.copyWith(status: PinStatus.loading, message: ''));

    try {
      await _repository.changePin(
        oldPin: oldPin,
        newPin: newPin,
        confirmPin: confirmPin,
        password: password,
      );

      _safeEmit(
        state.copyWith(
          status: PinStatus.success,
          hasPin: true,
          isLocked: false,
          lockedUntil: 0,
          message: 'Transaction PIN changed successfully.',
        ),
      );
    } on PinException catch (e) {
      _safeEmit(state.copyWith(status: PinStatus.failure, message: e.message));
    } catch (_) {
      _safeEmit(
        state.copyWith(
          status: PinStatus.failure,
          message: 'Unable to confirm PIN change.',
        ),
      );
    }
  }
}
