import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/supabase_setup/supabase_initializer.dart';

import '../models/transaction_model.dart';

class TransactionReceiptException implements Exception {
  final String message;

  const TransactionReceiptException(this.message);

  @override
  String toString() => message;
}

class TransactionReceiptService {
  final Dio _dio;

  final FirebaseAuth _auth;

  final String _publishableKey;

  static const int _maxPdfSize = 1024 * 1024;

  TransactionReceiptService(this._dio, this._auth, this._publishableKey);

  String get _endpoint =>
      '${SupabaseInitializer.supabaseUrl}'
      '/functions/v1/finetech-receipts';

  void _verifyUser(String userId) {
    if (userId.isEmpty || _auth.currentUser?.uid != userId) {
      throw const TransactionReceiptException('Please login again.');
    }
  }

  String getFileName(TransactionModel transaction) {
    final safeReference = transaction.transferId.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );

    return 'Paymate_Receipt_$safeReference.pdf';
  }

  Future<Uint8List> generateReceipt({
    required String userId,
    required TransactionModel transaction,
  }) async {
    _verifyUser(userId);

    if (!transaction.isCompleted) {
      throw const TransactionReceiptException(
        'Receipt is available only for '
        'completed transactions.',
      );
    }

    final validTransactionId = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-'
      r'[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      caseSensitive: false,
    );

    if (!validTransactionId.hasMatch(transaction.id)) {
      throw const TransactionReceiptException('Invalid transaction reference.');
    }

    try {
      final user = _auth.currentUser;

      if (user == null || user.uid != userId) {
        throw const TransactionReceiptException('Please login again.');
      }

      final token = await user.getIdToken(true);

      _verifyUser(userId);

      if (token == null || token.isEmpty) {
        throw const TransactionReceiptException('Your session has expired.');
      }

      final response = await _dio.post<List<int>>(
        _endpoint,

        data: {'transactionId': transaction.id},
        options: Options(
          followRedirects: false,
          headers: {
            'Authorization': 'Bearer $token',
            'apikey': _publishableKey,
            'Accept': 'application/pdf',
            'Content-Type': 'application/json',
          },
          responseType: ResponseType.bytes,
        ),
      );

      _verifyUser(userId);

      final contentType = response.headers.value('content-type') ?? '';

      if (!contentType.toLowerCase().startsWith('application/pdf')) {
        throw const TransactionReceiptException('Invalid receipt response.');
      }

      final bytes = response.data;

      if (bytes == null || bytes.length < 5 || bytes.length > _maxPdfSize) {
        throw const TransactionReceiptException('Invalid receipt file.');
      }

      final isPdf =
          bytes[0] == 0x25 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x44 &&
          bytes[3] == 0x46 &&
          bytes[4] == 0x2D;

      if (!isPdf) {
        throw const TransactionReceiptException(
          'The downloaded file is not a valid PDF.',
        );
      }

      return Uint8List.fromList(bytes);
    } on TransactionReceiptException {
      rethrow;
    } on FirebaseAuthException {
      throw const TransactionReceiptException(
        'Unable to verify your login. '
        'Please try again or login again.',
      );
    } on DioException catch (error) {
      throw _handleDioError(error);
    } catch (_) {
      throw const TransactionReceiptException(
        'Unable to download receipt. '
        'Please try again.',
      );
    }
  }

  TransactionReceiptException _handleDioError(DioException error) {
    final statusCode = error.response?.statusCode;

    switch (statusCode) {
      case 400:
        return const TransactionReceiptException(
          'Invalid transaction reference.',
        );

      case 401:
        return const TransactionReceiptException(
          'Your session has expired. '
          'Please login again.',
        );

      case 403:
        return const TransactionReceiptException(
          'You cannot access this receipt.',
        );

      case 404:
        return const TransactionReceiptException(
          'Transaction or receipt service not found.',
        );

      case 409:
        return const TransactionReceiptException(
          'Receipt is available only for '
          'completed transactions.',
        );

      case 422:
        return const TransactionReceiptException('Invalid transaction data.');

      case 429:
        return const TransactionReceiptException(
          'Too many requests. '
          'Please try again later.',
        );

      case 500:
      case 502:
      case 503:
      case 504:
        return const TransactionReceiptException(
          'Receipt service is temporarily unavailable.',
        );
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return const TransactionReceiptException(
          'Please check your internet connection '
          'and try again.',
        );

      default:
        return const TransactionReceiptException('Unable to download receipt.');
    }
  }
}
