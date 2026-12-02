import 'package:finetech_app/core/constants/firestore_collections.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/transaction_model.dart';

class TransactionException implements Exception {
  final String message;

  const TransactionException(this.message);

  @override
  String toString() => message;
}

class TransactionPage {
  final List<TransactionModel> transactions;

  final DocumentSnapshot<Map<String, dynamic>>? lastDocument;

  final bool hasMore;

  TransactionPage({
    required List<TransactionModel> transactions,
    required this.lastDocument,
    required this.hasMore,
  }) : transactions = List.unmodifiable(transactions);
}

class TransactionRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  TransactionRepository(this._firestore, this._auth);

  String? get currentUserId => _auth.currentUser?.uid;

  Stream<String?> get authUserIds =>
      _auth.authStateChanges().map((user) => user?.uid).distinct();

  void _verifyUser(String userId) {
    if (userId.isEmpty || _auth.currentUser?.uid != userId) {
      throw const TransactionException('Please login again.');
    }
  }

  CollectionReference<Map<String, dynamic>> _collection(String userId) {
    _verifyUser(userId);

    return _firestore
        .collection(FirestoreCollections.users)
        .doc(userId)
        .collection(FirestoreCollections.transactions);
  }

  Future<TransactionPage> getTransactions({
    required String userId,
    int pageSize = 20,
    DocumentSnapshot<Map<String, dynamic>>? lastDocument,
  }) async {
    _verifyUser(userId);

    if (pageSize < 1 || pageSize > 50) {
      throw const TransactionException('Invalid transaction page size.');
    }

    final collection = _collection(userId);

    Query<Map<String, dynamic>> query = collection.orderBy(
      'createdAt',
      descending: true,
    );

    if (lastDocument != null) {
      if (lastDocument.reference.parent.path != collection.path) {
        throw const TransactionException('Invalid transaction page.');
      }

      query = query.startAfterDocument(lastDocument);
    }

    try {
      final snapshot = await query
          .limit(pageSize + 1)
          .get(const GetOptions(source: Source.server));

      _verifyUser(userId);

      final hasMore = snapshot.docs.length > pageSize;

      final pageDocuments = snapshot.docs.take(pageSize).toList();

      final transactions = pageDocuments
          .map(TransactionModel.fromFirestore)
          .toList();

      return TransactionPage(
        transactions: transactions,
        lastDocument: pageDocuments.isEmpty ? null : pageDocuments.last,
        hasMore: hasMore,
      );
    } on TransactionException {
      rethrow;
    } on FormatException {
      throw const TransactionException('Invalid transaction data received.');
    } on FirebaseException catch (e) {
      throw _firestoreError(e);
    }
  }

  Future<List<TransactionModel>> getRecentTransactions({
    required String userId,
    int limit = 4,
  }) async {
    final page = await getTransactions(userId: userId, pageSize: limit);

    return page.transactions;
  }

  Future<TransactionModel> getTransactionById({
    required String userId,
    required String transactionId,
  }) async {
    _verifyUser(userId);

    if (transactionId.isEmpty || transactionId.contains('/')) {
      throw const TransactionException('Invalid transaction reference.');
    }

    try {
      final snapshot = await _collection(userId)
          .doc(transactionId)
          .get(const GetOptions(source: Source.server));

      _verifyUser(userId);

      if (!snapshot.exists) {
        throw const TransactionException('Transaction not found.');
      }

      return TransactionModel.fromFirestore(snapshot);
    } on TransactionException {
      rethrow;
    } on FormatException {
      throw const TransactionException('Invalid transaction data received.');
    } on FirebaseException catch (e) {
      throw _firestoreError(e);
    }
  }

  TransactionException _firestoreError(FirebaseException error) {
    switch (error.code) {
      case 'permission-denied':
        return const TransactionException(
          'You are not allowed to access these transactions.',
        );

      case 'unauthenticated':
        return const TransactionException(
          'Your session has expired. Please login again.',
        );

      case 'unavailable':
      case 'deadline-exceeded':
        return const TransactionException(
          'Unable to connect. Please check your internet.',
        );

      case 'failed-precondition':
        return const TransactionException(
          'Transaction history is temporarily unavailable.',
        );

      default:
        return const TransactionException(
          'Unable to load transactions. Please try again.',
        );
    }
  }
}
