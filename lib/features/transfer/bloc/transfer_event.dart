import 'package:equatable/equatable.dart';

abstract class TransferEvent extends Equatable {
  const TransferEvent();

  @override
  List<Object?> get props => [];
}

class TransferStarted extends TransferEvent {
  final String userId;
  final String? qrCode;
  final String? accountNumber;

  const TransferStarted(this.userId, {this.qrCode, this.accountNumber})
      : assert(qrCode == null || accountNumber == null);

  @override
  List<Object?> get props => [userId, qrCode, accountNumber];
}

class TransferPayeeSelected extends TransferEvent {
  final String beneficiaryId;

  const TransferPayeeSelected(this.beneficiaryId);

  @override
  List<Object?> get props => [beneficiaryId];
}

class TransferAmountChanged extends TransferEvent {
  final int amount;

  const TransferAmountChanged(this.amount);

  @override
  List<Object?> get props => [amount];
}

class TransferCodeRequested extends TransferEvent {
  const TransferCodeRequested();
}

class TransferSubmitted extends TransferEvent {
  final String requestId;
  final String pin;

  const TransferSubmitted(this.requestId, {required this.pin});

  @override
  List<Object?> get props => [requestId];

  @override
  String toString() => 'TransferSubmitted';
}

class TransferStatusRequested extends TransferEvent {
  final String requestId;

  const TransferStatusRequested(this.requestId);

  @override
  List<Object?> get props => [requestId];
}

class TransferCancellationRequested extends TransferEvent {
  final String requestId;
  const TransferCancellationRequested(this.requestId);
  @override
  List<Object?> get props => [requestId];
}
