import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class TransactionModel extends Equatable {
  final String id;
  final String transferId;
  final String type;
  final String paymentMode;
  final int amount;
  final String currency;
  final String counterpartyUid;
  final String status;
  final DateTime createdAt;

  const TransactionModel({
    required this.id,
    required this.transferId,
    required this.type,
    required this.paymentMode,
    required this.amount,
    required this.currency,
    required this.counterpartyUid,
    required this.status,
    required this.createdAt,
  });

  bool get isCredit => type == 'credit';

  bool get isDebit => type == 'debit';

  bool get isQrPayment => paymentMode == 'qr';

  bool get isTopUp => paymentMode == 'topup';

  bool get isCompleted => status == 'completed';

  String get title {
    if (isTopUp) return 'Money Added';

    if (isQrPayment) {
      return isCredit ? 'QR Payment Received' : 'QR Payment Sent';
    }

    return isCredit ? 'Money Received' : 'Money Sent';
  }

  String get paymentMethod {
    if (isTopUp) return 'Add Money';
    return isQrPayment ? 'QR Payment' : 'Bank Transfer';
  }

  int get signedAmount => isCredit ? amount : -amount;

  factory TransactionModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    if (!document.exists || data == null) {
      throw const FormatException('Transaction not found.');
    }

    return TransactionModel.fromMap(document.id, data);
  }

  factory TransactionModel.fromMap(
    String documentId,
    Map<String, dynamic> data,
  ) {
    final transferId = data['transferId'];
    final type = data['type'];
    final rawAmount = data['amount'];
    final currency = data['currency'];
    final counterpartyUid = data['counterpartyUid'];
    final status = data['status'];
    final rawCreatedAt = data['createdAt'];

    final paymentMode = data['paymentMode'] ?? 'beneficiary';

    if (transferId is! String ||
        transferId.isEmpty ||
        transferId != documentId) {
      throw const FormatException('Invalid transaction reference.');
    }

    if (type is! String || (type != 'credit' && type != 'debit')) {
      throw const FormatException('Invalid transaction type.');
    }

    if (rawAmount is! num ||
        !rawAmount.isFinite ||
        rawAmount <= 0 ||
        rawAmount != rawAmount.roundToDouble()) {
      throw const FormatException('Invalid transaction amount.');
    }

    if (currency != 'PKR') {
      throw const FormatException('Unsupported transaction currency.');
    }

    if (paymentMode is! String ||
        (paymentMode != 'beneficiary' &&
            paymentMode != 'qr' &&
            paymentMode != 'topup')) {
      throw const FormatException('Invalid payment method.');
    }

    if (counterpartyUid is! String || counterpartyUid.isEmpty) {
      throw const FormatException('Invalid transaction counterparty.');
    }

    if (status is! String || status.isEmpty) {
      throw const FormatException('Invalid transaction status.');
    }

    if (paymentMode == 'topup' && (type != 'credit' || status != 'completed')) {
      throw const FormatException('Invalid top-up transaction.');
    }

    if (rawCreatedAt is! Timestamp) {
      throw const FormatException('Invalid transaction date.');
    }

    return TransactionModel(
      id: documentId,
      transferId: transferId,
      type: type,
      paymentMode: paymentMode,
      amount: rawAmount.toInt(),
      currency: 'PKR',
      counterpartyUid: counterpartyUid,
      status: status,
      createdAt: rawCreatedAt.toDate(),
    );
  }

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [
    id,
    transferId,
    type,
    paymentMode,
    amount,
    currency,
    counterpartyUid,
    status,
    createdAt,
  ];
}
