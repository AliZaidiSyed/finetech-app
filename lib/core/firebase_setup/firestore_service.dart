import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _firestore;

  FirestoreService(this._firestore);

  CollectionReference<Map<String, dynamic>> collection(String collectionName) =>
      _firestore.collection(collectionName);

  DocumentReference<Map<String, dynamic>> document({
    required String collectionName,
    required String documentId,
  }) {
    return _firestore.collection(collectionName).doc(documentId);
  }
}
