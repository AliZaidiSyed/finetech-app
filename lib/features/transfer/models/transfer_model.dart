import 'package:equatable/equatable.dart';

class TransferModel extends Equatable {
  final String transferId;
  final int amount;
  final String currency;
  final String recipientName;
  final String status;

  const TransferModel({
    required this.transferId,
    required this.amount,
    required this.currency,
    required this.recipientName,
    required this.status,
  });

  factory TransferModel.fromJson(Map<String, dynamic> json) {
    return TransferModel(
      transferId: json['transferId'] as String,
      amount: (json['amount'] as num).toInt(),
      currency: json['currency'] as String,
      recipientName: json['recipientName'] as String,
      status: json['status'] as String,
    );
  }

  @override
  List<Object?> get props => [
    transferId,
    amount,
    currency,
    recipientName,
    status,
  ];
}
