import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/constants/firestore_collections.dart';

import '../../transactions/models/transaction_model.dart';

import '../models/financial_analytics_model.dart';

class FinancialAnalyticsException implements Exception {
  final String message;

  const FinancialAnalyticsException(this.message);

  @override
  String toString() => message;
}

class FinancialAnalyticsRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const int _pageSize = 100;

  const FinancialAnalyticsRepository(this._firestore, this._auth);

  String? get currentUserId => _auth.currentUser?.uid;

  Stream<String?> get authUserIds =>
      _auth.authStateChanges().map((user) => user?.uid).distinct();

  // Only authenticated account owners.
  void _verifyUser(String userId) {
    if (userId.isEmpty || currentUserId != userId) {
      throw const FinancialAnalyticsException('Please login again.');
    }
  }

  Future<FinancialAnalyticsModel> getAnalytics({
    required String userId,
    required AnalyticsPeriod period,
  }) async {
    _verifyUser(userId);

    final range = AnalyticsDateRange.current(period);

    final collection = _firestore
        .collection(FirestoreCollections.users)
        .doc(userId)
        .collection(FirestoreCollections.transactions);

    // Fetch only the selected date range.
    final baseQuery = collection
        .where(
          'createdAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(range.start),
        )
        .where('createdAt', isLessThan: Timestamp.fromDate(range.end))
        .orderBy('createdAt');

    final transactions = <TransactionModel>[];

    DocumentSnapshot<Map<String, dynamic>>? lastDocument;

    try {
      // Pagination prevents oversized responses.
      while (true) {
        _verifyUser(userId);

        Query<Map<String, dynamic>> query = baseQuery;

        if (lastDocument != null) {
          query = query.startAfterDocument(lastDocument);
        }

        final snapshot = await query
            .limit(_pageSize)
            .get(const GetOptions(source: Source.server));

        _verifyUser(userId);

        if (snapshot.docs.isEmpty) {
          break;
        }

        for (final document in snapshot.docs) {
          transactions.add(TransactionModel.fromFirestore(document));
        }

        lastDocument = snapshot.docs.last;

        if (snapshot.docs.length < _pageSize) {
          break;
        }
      }

      _verifyUser(userId);

      return FinancialAnalyticsModel.fromTransactions(
        range: range,
        transactions: transactions,
      );
    } on FinancialAnalyticsException {
      rethrow;
    } on FormatException {
      throw const FinancialAnalyticsException(
        'Invalid transaction data received.',
      );
    } on FirebaseException catch (error) {
      switch (error.code) {
        case 'permission-denied':
        case 'unauthenticated':
          throw const FinancialAnalyticsException(
            'Unable to access your transactions.',
          );

        case 'unavailable':
        case 'deadline-exceeded':
          throw const FinancialAnalyticsException(
            'Please check your internet connection.',
          );

        default:
          throw const FinancialAnalyticsException(
            'Unable to load financial analytics.',
          );
      }
    }
  }
}
