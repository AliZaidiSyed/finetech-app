import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class AccountModel extends Equatable {
  final String ownerUid;
  final double balance;
  final String currency;
  final String accountNumber;
  final DateTime? createdAt;

  const AccountModel({
    required this.ownerUid,
    required this.balance,
    required this.currency,
    required this.accountNumber,
    this.createdAt,
  });

  factory AccountModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    if (!document.exists || data == null) {
      throw FormatException("Account not found");
    }

    final rawBalance = data['balance'];

    if (rawBalance is! num) {
      throw FormatException("Invalid account balance");
    }

    final rawCreatedAt = data['createdAt'];

    return AccountModel(
      ownerUid: data['ownerUid'] as String,
      balance: rawBalance.toDouble(),
      currency: data['currency'] as String,
      accountNumber: data['accountNumber'] as String,
      createdAt: rawCreatedAt is Timestamp ? rawCreatedAt.toDate() : null,
    );
  }

  @override
  List<Object?> get props => [
    ownerUid,
    balance,
    currency,
    accountNumber,
    createdAt,
  ];
}
