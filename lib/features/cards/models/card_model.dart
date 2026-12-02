import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class CardModel extends Equatable {
  final String ownerUid;

  final String cardholderName;

  final String lastFour;

  final bool isDemo;

  final bool isFrozen;

  final DateTime createdAt;

  final DateTime updatedAt;

  const CardModel({
    required this.ownerUid,
    required this.cardholderName,
    required this.lastFour,
    required this.isDemo,
    required this.isFrozen,
    required this.createdAt,
    required this.updatedAt,
  });

  String get displayCardholderName =>
      cardholderName == 'FINETECH USER' ? 'CARD HOLDER' : cardholderName;

  String get maskedCardNumber => '•••• $lastFour';

  String get demoCardReference => '•••• $lastFour';

  int get expiryMonth => createdAt.toUtc().month;

  int get expiryYear => createdAt.toUtc().year + 3;

  String get expiryDate {
    final month = expiryMonth.toString().padLeft(2, '0');

    final year = (expiryYear % 100).toString().padLeft(2, '0');

    return '$month/$year';
  }

  DateTime get expiresAt => DateTime.utc(expiryYear, expiryMonth + 1, 1);

  bool get isExpired => !DateTime.now().toUtc().isBefore(expiresAt);

  bool get isActive => !isFrozen && !isExpired;

  String get status {
    if (isExpired) {
      return 'Expired';
    }

    if (isFrozen) {
      return 'Frozen';
    }

    return 'Active';
  }

  factory CardModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    if (!document.exists || data == null) {
      throw const FormatException('Virtual card not found.');
    }

    final ownerUid = data['ownerUid'];

    final cardholderName = data['cardholderName'];

    final lastFour = data['lastFour'];

    final isDemo = data['isDemo'];

    final isFrozen = data['isFrozen'];

    final createdAt = data['createdAt'];

    final updatedAt = data['updatedAt'];

    if (ownerUid is! String || ownerUid.isEmpty || ownerUid != document.id) {
      throw const FormatException('Invalid card owner.');
    }

    if (cardholderName is! String ||
        cardholderName.trim().isEmpty ||
        cardholderName.runes.length > 60) {
      throw const FormatException('Invalid cardholder name.');
    }

    if (lastFour is! String || !RegExp(r'^[0-9]{4}$').hasMatch(lastFour)) {
      throw const FormatException('Invalid card reference.');
    }

    if (isDemo != true) {
      throw const FormatException('Unsupported card type.');
    }

    if (isFrozen is! bool) {
      throw const FormatException('Invalid card status.');
    }

    if (createdAt is! Timestamp || updatedAt is! Timestamp) {
      throw const FormatException('Invalid card dates.');
    }

    if (updatedAt.toDate().isBefore(createdAt.toDate())) {
      throw const FormatException('Invalid card update date.');
    }

    return CardModel(
      ownerUid: ownerUid,
      cardholderName: cardholderName,
      lastFour: lastFour,
      isDemo: true,
      isFrozen: isFrozen,
      createdAt: createdAt.toDate(),
      updatedAt: updatedAt.toDate(),
    );
  }

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [
    ownerUid,
    cardholderName,
    lastFour,
    isDemo,
    isFrozen,
    createdAt,
    updatedAt,
  ];
}
