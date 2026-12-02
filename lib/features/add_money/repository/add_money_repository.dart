import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/supabase_setup/supabase_initializer.dart';

import '../../accounts/models/account_model.dart';
import '../../accounts/repository/account_repository.dart';

import '../models/add_money_model.dart';

class AddMoneyException implements Exception {
  final String message;

  const AddMoneyException(this.message);

  @override
  String toString() => message;
}

class PendingTopUp {
  final String requestId;
  final int amount;

  const PendingTopUp({required this.requestId, required this.amount});

  Map<String, dynamic> toJson() => {'requestId': requestId, 'amount': amount};

  factory PendingTopUp.fromJson(Map<String, dynamic> json) {
    final id = json['requestId'];
    final amount = json['amount'];

    final validId = RegExp(
      r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-'
      r'[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
    );

    if (id is! String ||
        !validId.hasMatch(id) ||
        amount is! int ||
        amount < AddMoneyModel.minAmount ||
        amount > AddMoneyModel.maxAmount) {
      throw const AddMoneyException('Unable to restore previous top-up.');
    }

    return PendingTopUp(requestId: id, amount: amount);
  }
}

class TopUpResult {
  final String requestId;
  final int amount;
  final String status;

  const TopUpResult({
    required this.requestId,
    required this.amount,
    required this.status,
  });

  bool get isCompleted => status == 'completed';

  String get message =>
      isCompleted ? 'Money added successfully.' : 'Daily top-up limit reached.';
}

class AddMoneyRepository {
  final AccountRepository _accountRepository;
  final FirebaseAuth _auth;
  final Dio _dio;

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool _submitting = false;

  AddMoneyRepository(this._accountRepository, this._auth, this._dio);

  String? get currentUserId => _auth.currentUser?.uid;

  Stream<String?> get authUserIds =>
      _auth.authStateChanges().map((user) => user?.uid).distinct();

  String get _endpoint =>
      '${SupabaseInitializer.supabaseUrl}'
      '/functions/v1/finetech-add-money';

  String _pendingKey(String uid) => 'finetech_pending_topup_$uid';

  void _verifyUser(String uid) {
    if (uid.isEmpty || currentUserId != uid) {
      throw const AddMoneyException('Please login again.');
    }
  }

  // Generate a unique UUID v4.
  String _generateRequestId() {
    final random = Random.secure();

    final bytes = List<int>.generate(16, (_) => random.nextInt(256));

    bytes[6] = (bytes[6] & 0x0f) | 0x40;

    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  // Fetch existing account balance.
  Future<AccountModel> getAccount(String uid) async {
    _verifyUser(uid);

    try {
      final account = await _accountRepository.getAccount(uid);

      _verifyUser(uid);

      return account;
    } on AddMoneyException {
      rethrow;
    } catch (_) {
      throw const AddMoneyException(
        'Unable to load account. Please try again.',
      );
    }
  }

  // Restore any previous unresolved request.
  Future<PendingTopUp?> loadPending(String uid) async {
    _verifyUser(uid);

    final raw = await _storage.read(key: _pendingKey(uid));

    _verifyUser(uid);

    if (raw == null) return null;

    return PendingTopUp.fromJson(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
  }

  // Prepare a new request or reuse an existing one.
  Future<PendingTopUp> prepareTopUp(
    String uid,
    int amount, {
    required bool expectPending,
  }) async {
    _verifyUser(uid);

    final previous = await loadPending(uid);

    if (previous != null) {
      if (previous.amount != amount) {
        throw const AddMoneyException(
          'Please resolve the previous top-up first.',
        );
      }

      return previous;
    }

    if (expectPending) {
      throw const AddMoneyException(
        'Previous top-up status has changed. Please retry.',
      );
    }

    if (amount < AddMoneyModel.minAmount || amount > AddMoneyModel.maxAmount) {
      throw const AddMoneyException('Enter PKR 1 to 50,000.');
    }

    return PendingTopUp(requestId: _generateRequestId(), amount: amount);
  }

  // Submit the request to Supabase.
  Future<TopUpResult> submitTopUp({
    required String uid,
    required PendingTopUp pending,
  }) async {
    _verifyUser(uid);

    if (_submitting) {
      throw const AddMoneyException('A top-up is already being processed.');
    }

    _submitting = true;

    try {
      final existing = await loadPending(uid);

      if (existing != null &&
          (existing.requestId != pending.requestId ||
              existing.amount != pending.amount)) {
        throw const AddMoneyException(
          'Please resolve the previous top-up first.',
        );
      }

      // Persist the request before contacting the backend.
      if (existing == null) {
        await _storage.write(
          key: _pendingKey(uid),
          value: jsonEncode(pending.toJson()),
        );
      }

      _verifyUser(uid);

      final token = await _auth.currentUser?.getIdToken();

      _verifyUser(uid);

      if (token == null || token.isEmpty) {
        throw const AddMoneyException(
          'Authentication failed. Please login again.',
        );
      }

      final response = await _dio.post(
        _endpoint,

        data: {
          'action': 'addMoney',
          'amount': pending.amount,
          'requestId': pending.requestId,
        },

        options: Options(
          contentType: Headers.jsonContentType,

          headers: {
            'Authorization': 'Bearer $token',
            'apikey': SupabaseInitializer.supabasePublishableKey,
          },

          followRedirects: false,

          sendTimeout: const Duration(seconds: 30),

          receiveTimeout: const Duration(seconds: 60),
        ),
      );

      _verifyUser(uid);

      if (response.data is! Map) {
        throw const AddMoneyException('Invalid server response.');
      }

      final data = Map<String, dynamic>.from(response.data as Map);

      final status = data['status'];

      // Validate the backend response.
      if (data['requestId'] != pending.requestId ||
          data['amount'] != pending.amount ||
          data['currency'] != 'PKR' ||
          (status != 'completed' && status != 'rejected')) {
        throw const AddMoneyException(
          'Unable to confirm top-up. Please retry.',
        );
      }

      return TopUpResult(
        requestId: pending.requestId,
        amount: pending.amount,
        status: status as String,
      );
    } on AddMoneyException {
      rethrow;
    } on DioException catch (error) {
      final status = error.response?.statusCode;

      if (status == 401) {
        throw const AddMoneyException('Session expired. Please login again.');
      }

      if (status == 403) {
        throw const AddMoneyException(
          'Add Money is unavailable for this account.',
        );
      }

      if (status == 404) {
        throw const AddMoneyException('Account or service not found.');
      }

      throw const AddMoneyException(
        'Unable to confirm top-up. '
        'Please retry the same request.',
      );
    } catch (_) {
      throw const AddMoneyException('Unable to confirm top-up. Please retry.');
    } finally {
      _submitting = false;
    }
  }

  // Clear the pending request after a confirmed result.
  Future<void> acknowledgeTopUp(String uid, TopUpResult result) async {
    _verifyUser(uid);

    final pending = await loadPending(uid);

    _verifyUser(uid);

    if (pending != null &&
        pending.requestId == result.requestId &&
        pending.amount == result.amount) {
      await _storage.delete(key: _pendingKey(uid));
    }
  }
}
