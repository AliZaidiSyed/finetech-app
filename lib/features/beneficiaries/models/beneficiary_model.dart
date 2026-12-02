import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class BeneficiaryModel extends Equatable {
  final String id;
  final String ownerUid;
  final String name;
  final String bankName;
  final String accountNumber;
  final bool isQrPayment;
  final bool isManualTransfer;

  bool get isDirectPayment => isQrPayment || isManualTransfer;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const BeneficiaryModel({
    required this.id,
    required this.ownerUid,
    required this.name,
    required this.bankName,
    required this.accountNumber,
    this.isQrPayment = false,
    this.isManualTransfer = false,
    this.createdAt,
    this.updatedAt,
  });

  factory BeneficiaryModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    if (data == null) {
      throw FormatException("Beneficiary document is empty");
    }

    final created = data['createdAt'];
    final updated = data['updatedAt'];

    return BeneficiaryModel(
      id: doc.id,
      ownerUid: data['ownerUid'] as String,
      name: data['name'] as String,
      bankName: data['bankName'] as String,
      accountNumber: data['accountNumber'] as String,
      createdAt: created is Timestamp ? created.toDate() : null,
      updatedAt: updated is Timestamp ? updated.toDate() : null,
    );
  }
  String get displayBankName =>
      bankName.trim().toLowerCase() == 'finetech demo' ? 'Paymate' : bankName;

  static String storageBankName(String value) =>
      const ['paymate', 'finetech'].contains(value.trim().toLowerCase())
      ? 'FineTech Demo'
      : value;

  String get maskedAccountNumber {
    if (accountNumber.length <= 4) {
      return accountNumber;
    }
    return '•••• ${accountNumber.substring(accountNumber.length - 4)}';
  }

  @override
  List<Object?> get props => [
    id,
    ownerUid,
    name,
    bankName,
    accountNumber,
    isQrPayment,
    isManualTransfer,
    createdAt,
    updatedAt,
  ];
}
