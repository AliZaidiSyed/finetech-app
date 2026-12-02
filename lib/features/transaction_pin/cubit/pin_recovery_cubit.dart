import 'package:flutter_bloc/flutter_bloc.dart';

import '../model/pin_recovery_model.dart';
import '../repository/pin_recovery_repository.dart';

import 'pin_recovery_state.dart';

class PinRecoveryCubit extends Cubit<PinRecoveryState> {
  final PinRecoveryRepository _repository;

  final String _userId;

  PinRecoveryCubit(PinRecoveryRepository repository)
    : _repository = repository,
      _userId = repository.currentUserId ?? '',
      super(const PinRecoveryState());

  void _safeEmit(PinRecoveryState newState) {
    if (isClosed) return;

    if (_userId.isEmpty || _repository.currentUserId != _userId) {
      emit(
        const PinRecoveryState(
          status: PinRecoveryStatus.failure,
          message: 'Your session has changed. Please login again.',
        ),
      );

      return;
    }

    emit(newState);
  }

  bool _checkSession() {
    if (isClosed) return false;

    if (_userId.isEmpty || _repository.currentUserId != _userId) {
      _safeEmit(
        const PinRecoveryState(
          status: PinRecoveryStatus.failure,
          message: 'Please login again.',
        ),
      );

      return false;
    }

    return true;
  }

  bool get _operationBlocked =>
      isClosed || state.isBusy || state.status == PinRecoveryStatus.success;

  void _showError(String message) {
    _safeEmit(
      PinRecoveryState(
        status: PinRecoveryStatus.failure,
        challenge: state.challenge,
        message: message,
        emailVerificationRequired: state.emailVerificationRequired,
        resetOutcomeUnknown: state.resetOutcomeUnknown,
      ),
    );
  }

  bool _isValidPin(String pin) => RegExp(r'^[0-9]{6}$').hasMatch(pin);

  bool _isWeakPin(String pin) {
    const weakPins = ['123456', '654321', '112233', '121212', '123123'];

    return weakPins.contains(pin) || RegExp(r'^(\d)\1{5}$').hasMatch(pin);
  }

  Future<void> sendVerificationEmail({required String password}) async {
    if (_operationBlocked || !_checkSession()) {
      return;
    }

    if (password.isEmpty) {
      _showError('Enter your account password.');

      return;
    }

    final previousChallenge = state.challenge;

    final previousUnknown = state.resetOutcomeUnknown;

    _safeEmit(
      PinRecoveryState(
        status: PinRecoveryStatus.sendingVerification,
        challenge: previousChallenge,
        resetOutcomeUnknown: previousUnknown,
      ),
    );

    try {
      final emailSent = await _repository.sendVerificationEmail(
        userId: _userId,
        password: password,
      );

      _safeEmit(
        PinRecoveryState(
          status: PinRecoveryStatus.emailVerificationSent,
          challenge: previousChallenge,
          emailVerificationRequired: emailSent,
          resetOutcomeUnknown: previousUnknown,
          message: emailSent
              ? 'Verification email sent. Open the link '
                    'in your inbox, then request an OTP.'
              : 'Your email is already verified. '
                    'You can request a recovery OTP.',
        ),
      );
    } on PinRecoveryException catch (e) {
      _safeEmit(
        PinRecoveryState(
          status: PinRecoveryStatus.failure,
          challenge: previousChallenge,
          emailVerificationRequired: true,
          resetOutcomeUnknown: previousUnknown,
          message: e.message,
        ),
      );
    } catch (_) {
      _safeEmit(
        PinRecoveryState(
          status: PinRecoveryStatus.failure,
          challenge: previousChallenge,
          emailVerificationRequired: true,
          resetOutcomeUnknown: previousUnknown,
          message: 'Unable to send verification email.',
        ),
      );
    }
  }

  Future<void> requestOtp({required String password}) {
    return _requestCode(password: password, isResend: false);
  }

  Future<void> resendOtp({required String password}) {
    return _requestCode(password: password, isResend: true);
  }

  Future<void> _requestCode({
    required String password,
    required bool isResend,
  }) async {
    if (_operationBlocked || !_checkSession()) {
      return;
    }

    if (password.isEmpty) {
      _showError('Enter your account password.');

      return;
    }

    final previousChallenge = state.challenge;

    final previousUnknown = state.resetOutcomeUnknown;

    if (previousChallenge != null && !previousChallenge.canResend) {
      _showError(
        'Wait one minute before requesting '
        'another recovery code.',
      );

      return;
    }

    _safeEmit(
      PinRecoveryState(
        status: PinRecoveryStatus.requestingCode,
        challenge: previousChallenge,
        resetOutcomeUnknown: previousUnknown,
      ),
    );

    try {
      final PinRecoveryModel recovery;

      if (isResend) {
        recovery = await _repository.resendOtp(
          userId: _userId,
          password: password,
        );
      } else {
        recovery = await _repository.requestPinReset(
          userId: _userId,
          password: password,
        );
      }

      _safeEmit(
        PinRecoveryState(
          status: PinRecoveryStatus.codeSent,
          challenge: recovery,
          message: isResend
              ? 'A new verification code has been sent.'
              : 'Verification code sent to '
                    'your registered email.',
        ),
      );
    } on PinRecoveryException catch (e) {
      _safeEmit(
        PinRecoveryState(
          status: PinRecoveryStatus.failure,
          challenge: e.outcomeUnknown ? null : previousChallenge,
          emailVerificationRequired: e.emailVerificationRequired,
          resetOutcomeUnknown: previousUnknown,
          message: e.message,
        ),
      );
    } catch (_) {
      _safeEmit(
        PinRecoveryState(
          status: PinRecoveryStatus.failure,
          resetOutcomeUnknown: previousUnknown,

          message:
              'Unable to confirm the OTP request. '
              'Wait one minute before trying again.',
        ),
      );
    }
  }

  Future<void> resetPin({
    required String otp,
    required String newPin,
    required String confirmPin,
    required String password,
  }) async {
    if (_operationBlocked || !_checkSession()) {
      return;
    }

    final recovery = state.challenge;

    if (state.resetOutcomeUnknown) {
      _showError(
        'Your previous PIN reset could not be confirmed. '
        'Request a new recovery code if needed.',
      );

      return;
    }

    if (state.emailVerificationRequired) {
      _showError(
        'Verify your registered email and '
        'request a recovery code first.',
      );

      return;
    }

    if (recovery == null) {
      _showError('Request a recovery code first.');

      return;
    }

    if (!RegExp(r'^[0-9]{8}$').hasMatch(otp)) {
      _showError('Enter the 8-digit verification code.');

      return;
    }

    if (!_isValidPin(newPin)) {
      _showError('Enter a valid 6-digit transaction PIN.');

      return;
    }

    if (_isWeakPin(newPin)) {
      _showError('Please choose a stronger transaction PIN.');

      return;
    }

    if (newPin != confirmPin) {
      _showError('New PINs do not match.');

      return;
    }

    if (password.isEmpty) {
      _showError('Enter your account password.');

      return;
    }

    _safeEmit(
      PinRecoveryState(
        status: PinRecoveryStatus.resettingPin,
        challenge: recovery,
      ),
    );

    try {
      await _repository.resetPin(
        userId: _userId,
        challengeId: recovery.challengeId,
        otp: otp,
        newPin: newPin,
        confirmPin: confirmPin,
        password: password,
      );

      _safeEmit(
        const PinRecoveryState(
          status: PinRecoveryStatus.success,
          message: 'Transaction PIN reset successfully.',
        ),
      );
    } on PinRecoveryException catch (e) {
      _safeEmit(
        PinRecoveryState(
          status: e.outcomeUnknown
              ? PinRecoveryStatus.resetUnknown
              : PinRecoveryStatus.failure,

          challenge: recovery,
          emailVerificationRequired: e.emailVerificationRequired,
          resetOutcomeUnknown: e.outcomeUnknown,
          message: e.message,
        ),
      );
    } catch (_) {
      _safeEmit(
        PinRecoveryState(
          status: PinRecoveryStatus.resetUnknown,
          challenge: recovery,
          resetOutcomeUnknown: true,

          message:
              'PIN reset could not be confirmed. '
              'Request a new recovery code if needed.',
        ),
      );
    }
  }
}
