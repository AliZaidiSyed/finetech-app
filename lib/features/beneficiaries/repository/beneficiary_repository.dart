import 'package:finetech_app/core/constants/firestore_collections.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/beneficiary_model.dart';

class BeneficiaryRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  BeneficiaryRepository(this._firestore, this._auth);

  void _verifyUser(String uid) {
    if (uid.isEmpty || _auth.currentUser?.uid != uid) {
      throw StateError('User is not authenticated.');
    }
  }

  CollectionReference<Map<String, dynamic>> _collection(String uid) {
    _verifyUser(uid);

    return _firestore
        .collection(FirestoreCollections.users)
        .doc(uid)
        .collection(FirestoreCollections.beneficiaries);
  }

  Stream<List<BeneficiaryModel>> watchBeneficiaries(String uid) {
    return _collection(uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
          _verifyUser(uid);

          return snapshot.docs.map(BeneficiaryModel.fromFirestore).toList();
        });
  }

  Future<void> addBeneficiary({
    required String uid,
    required String name,
    required String bankName,
    required String accountNumber,
  }) async {
    final collection = _collection(uid);

    await collection.add({
      'ownerUid': uid,
      'name': name.trim(),
      'bankName': bankName.trim(),
      'accountNumber': accountNumber
          .replaceAll(RegExp(r'\s+'), '')
          .toUpperCase(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateBeneficiary({
    required String uid,
    required String beneficiaryId,
    required String name,
    required String bankName,
    required String accountNumber,
  }) async {
    await _collection(uid).doc(beneficiaryId).update({
      'name': name.trim(),
      'bankName': bankName.trim(),
      'accountNumber': accountNumber
          .replaceAll(RegExp(r'\s+'), '')
          .toUpperCase(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteBeneficiary({
    required String uid,
    required String beneficiaryId,
  }) async {
    await _collection(uid).doc(beneficiaryId).delete();
  }
}
