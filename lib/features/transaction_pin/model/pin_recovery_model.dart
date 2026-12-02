import 'package:equatable/equatable.dart';

class PinRecoveryModel extends Equatable {
  final String challengeId;
  final int expiresAt;
  final int resendAfter;

  const PinRecoveryModel({
    required this.challengeId,
    required this.expiresAt,
    required this.resendAfter,
  });

  bool get isExpired => DateTime.now().millisecondsSinceEpoch >= expiresAt;

  bool get canResend => DateTime.now().millisecondsSinceEpoch >= resendAfter;

  Duration get remainingTime {
    final remaining = expiresAt - DateTime.now().millisecondsSinceEpoch;

    return Duration(milliseconds: remaining > 0 ? remaining : 0);
  }

  Duration get resendRemaining {
    final remaining = resendAfter - DateTime.now().millisecondsSinceEpoch;

    return Duration(milliseconds: remaining > 0 ? remaining : 0);
  }

  factory PinRecoveryModel.fromJson(Map<String, dynamic> json) {
    final challengeId = json['challengeId'];
    final expiresAt = json['expiresAt'];
    final resendAfter = json['resendAfter'];

    if (json['success'] != true ||
        challengeId is! String ||
        !RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          caseSensitive: false,
        ).hasMatch(challengeId) ||
        expiresAt is! int ||
        resendAfter is! int ||
        expiresAt <= 0 ||
        resendAfter <= 0 ||
        resendAfter > expiresAt) {
      throw const FormatException('Invalid recovery response.');
    }

    return PinRecoveryModel(
      challengeId: challengeId,
      expiresAt: expiresAt,
      resendAfter: resendAfter,
    );
  }

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [challengeId, expiresAt, resendAfter];
}
