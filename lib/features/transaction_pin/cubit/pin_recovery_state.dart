import 'package:equatable/equatable.dart';

import '../model/pin_recovery_model.dart';

enum PinRecoveryStatus {
  initial,
  requestingCode,
  sendingVerification,
  emailVerificationSent,
  codeSent,
  resettingPin,
  success,
  failure,
  resetUnknown,
}

class PinRecoveryState extends Equatable {
  final PinRecoveryStatus status;

  final PinRecoveryModel? challenge;

  final String? message;

  final bool emailVerificationRequired;

  final bool resetOutcomeUnknown;

  const PinRecoveryState({
    this.status = PinRecoveryStatus.initial,
    this.challenge,
    this.message,
    this.emailVerificationRequired = false,
    this.resetOutcomeUnknown = false,
  });

  bool get isBusy =>
      status == PinRecoveryStatus.requestingCode ||
      status == PinRecoveryStatus.resettingPin ||
      status == PinRecoveryStatus.sendingVerification;

  bool get hasChallenge => challenge != null;

  bool get isOtpExpired => challenge?.isExpired ?? true;

  bool get canResend =>
      !isBusy &&
      status != PinRecoveryStatus.success &&
      (challenge?.canResend ?? true);

  bool get canReset =>
      !isBusy &&
      hasChallenge &&
      !emailVerificationRequired &&
      !resetOutcomeUnknown &&
      status != PinRecoveryStatus.success;

  Duration get remainingTime => challenge?.remainingTime ?? Duration.zero;

  Duration get resendRemaining => challenge?.resendRemaining ?? Duration.zero;

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [
    status,
    challenge,
    message,
    emailVerificationRequired,
    resetOutcomeUnknown,
  ];
}
