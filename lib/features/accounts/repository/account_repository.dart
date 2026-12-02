import 'package:finetech_app/core/constants/firestore_collections.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:finetech_app/features/accounts/models/account_model.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AccountRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  AccountRepository(this._firestore, this._auth);

  void _verifyUser(String userId) {
    if (userId.isEmpty || _auth.currentUser?.uid != userId) {
      throw StateError('User is not authenticated.');
    }
  }

  DocumentReference<Map<String, dynamic>> _accountRef(String userId) {
    _verifyUser(userId);

    return _firestore.collection(FirestoreCollections.accounts).doc(userId);
  }

  AccountModel _validateAccount(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    String userId,
  ) {
    _verifyUser(userId);

    final account = AccountModel.fromFirestore(snapshot);

    if (snapshot.id != userId ||
        account.ownerUid != userId ||
        !account.balance.isFinite ||
        account.balance < 0 ||
        account.currency != 'PKR') {
      throw const FormatException('Invalid account information.');
    }

    return account;
  }

  Future<AccountModel> getOrCreateAccount(String userId) async {
    final accountRef = _accountRef(userId);

    final existing = await accountRef.get(
      const GetOptions(source: Source.server),
    );

    _verifyUser(userId);

    if (existing.exists) {
      return _validateAccount(existing, userId);
    }

    await _firestore.runTransaction<void>((transaction) async {
      _verifyUser(userId);

      final snapshot = await transaction.get(accountRef);

      _verifyUser(userId);

      if (snapshot.exists) return;

      transaction.set(accountRef, {
        'ownerUid': userId,
        'balance': 0,
        'currency': 'PKR',
        'accountNumber': '0000',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });

    _verifyUser(userId);

    return getAccount(userId);
  }

  Future<AccountModel> getAccount(String userId) async {
    final accountRef = _accountRef(userId);

    final snapshot = await accountRef.get(
      const GetOptions(source: Source.server),
    );

    return _validateAccount(snapshot, userId);
  }
}
