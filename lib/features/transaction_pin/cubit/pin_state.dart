import 'package:equatable/equatable.dart';

enum PinStatus { initial, loading, ready, success, failure }

class PinState extends Equatable {
  final PinStatus status;
  final bool? hasPin;
  final bool isLocked;
  final int lockedUntil;
  final String message;

  const PinState({
    this.status = PinStatus.initial,
    this.hasPin,
    this.isLocked = false,
    this.lockedUntil = 0,
    this.message = '',
  });

  PinState copyWith({
    PinStatus? status,
    bool? hasPin,
    bool? isLocked,
    int? lockedUntil,
    String? message,
  }) {
    return PinState(
      status: status ?? this.status,
      hasPin: hasPin ?? this.hasPin,
      isLocked: isLocked ?? this.isLocked,
      lockedUntil: lockedUntil ?? this.lockedUntil,
      message: message ?? this.message,
    );
  }

  @override
  List<Object?> get props => [status, hasPin, isLocked, lockedUntil, message];
}
