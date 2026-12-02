import 'package:finetech_app/core/network/dio_client.dart';

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/supabase_setup/supabase_initializer.dart';

import '../../beneficiaries/models/beneficiary_model.dart';
import '../../beneficiaries/repository/beneficiary_repository.dart';

import '../models/transfer_model.dart';

class TransferException implements Exception {
  final String message;
  final bool statusUnknown;

  const TransferException(this.message, {this.statusUnknown = false});

  @override
  String toString() => message;
}

class PendingTransfer {
  final String requestId;
  final BeneficiaryModel beneficiary;
  final int amount;

  const PendingTransfer({
    required this.requestId,
    required this.beneficiary,
    required this.amount,
  });

  Map<String, dynamic> toJson() => {
    'requestId': requestId,
    'uid': beneficiary.ownerUid,
    'beneficiaryId': beneficiary.id,
    'name': beneficiary.name,
    'bankName': beneficiary.bankName,
    'recipientCode': beneficiary.accountNumber,
    'amount': amount,
    'isQrPayment': beneficiary.isQrPayment,
    'isManualTransfer': beneficiary.isManualTransfer,
  };

  factory PendingTransfer.fromJson(Map<String, dynamic> json) {
    return PendingTransfer(
      requestId: json['requestId'] as String,
      beneficiary: BeneficiaryModel(
        id: json['beneficiaryId'] as String,
        ownerUid: json['uid'] as String,
        name: json['name'] as String,
        bankName: json['bankName'] as String,
        accountNumber: json['recipientCode'] as String,
        isQrPayment: json['isQrPayment'] == true,
        isManualTransfer: json['isManualTransfer'] == true,
      ),
      amount: json['amount'] as int,
    );
  }

  bool matches(PendingTransfer other) =>
      requestId == other.requestId &&
      beneficiary.ownerUid == other.beneficiary.ownerUid &&
      beneficiary.id == other.beneficiary.id &&
      beneficiary.isQrPayment == other.beneficiary.isQrPayment &&
      beneficiary.isManualTransfer == other.beneficiary.isManualTransfer &&
      beneficiary.accountNumber == other.beneficiary.accountNumber &&
      amount == other.amount;
}

class TransferCancelledException implements Exception {
  const TransferCancelledException();
}

class TransferRepository {
  final Dio _dio;
  final FirebaseAuth _auth;
  final BeneficiaryRepository _beneficiaryRepository;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  bool _sending = false;

  String _pendingKey(String uid) => 'finetech_pending_transfer_$uid';

  void _checkUid(String uid) {
    if (uid.isEmpty || _auth.currentUser?.uid != uid) {
      throw const TransferException('Your login session has changed.');
    }
  }

  Future<PendingTransfer?> loadPending(String uid) async {
    _checkUid(uid);
    final raw = await _storage.read(key: _pendingKey(uid));
    _checkUid(uid);
    if (raw == null) return null;
    final pending = PendingTransfer.fromJson(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
    if (pending.beneficiary.ownerUid != uid) {
      throw const TransferException('Invalid saved transfer.');
    }
    return pending;
  }

  Future<void> acknowledgeTransfer(String uid, String requestId) async {
    final pending = await loadPending(uid);
    if (pending != null && pending.requestId == requestId) {
      await _storage.delete(key: _pendingKey(uid));
    }
  }

  final Dio _secureDio = DioClient.withTimeouts(
    connectTimeout: const Duration(seconds: 20),
    sendTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 30),
  );

  TransferRepository(this._dio, this._auth, this._beneficiaryRepository);

  String get _endpoint =>
      '${SupabaseInitializer.supabaseUrl}'
      '/functions/v1/finetech-transfer';

  Future<Map<String, dynamic>> _request(
    Map<String, dynamic> body, {
    bool isTransfer = false,
    String? expectedUid,
  }) async {
    final user = _auth.currentUser;

    if (user == null || (expectedUid != null && user.uid != expectedUid)) {
      throw const TransferException('Please login first.');
    }

    String? token;

    try {
      token = await user.getIdToken();
    } on FirebaseAuthException {
      throw const TransferException(
        'Authentication failed. Please login again.',
      );
    }

    if (token == null || token.isEmpty) {
      throw const TransferException('Unable to authenticate user.');
    }

    if (_auth.currentUser?.uid != user.uid) {
      throw const TransferException('Your login session has changed.');
    }

    try {
      final client = isTransfer ? _secureDio : _dio;

      final response = await client.post(
        _endpoint,
        data: body,
        options: Options(
          contentType: Headers.jsonContentType,
          headers: {
            'Authorization': 'Bearer $token',
            'apikey': SupabaseInitializer.supabasePublishableKey,
          },
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          followRedirects: false,
          validateStatus: (status) =>
              status != null && status >= 200 && status < 300,
        ),
      );

      if (_auth.currentUser?.uid != user.uid) {
        throw TransferException(
          'Your login session has changed.',
          statusUnknown: isTransfer,
        );
      }

      if (response.data is! Map) {
        throw TransferException(
          'Invalid server response.',
          statusUnknown: isTransfer,
        );
      }

      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      final data = e.response?.data;

      if (isTransfer && (statusCode == 409 || statusCode == 408)) {
        throw const TransferException(
          'Unable to confirm transfer. Check status.',
          statusUnknown: true,
        );
      }

      if (statusCode != null &&
          statusCode >= 400 &&
          statusCode < 500 &&
          data is Map &&
          data['error'] is String) {
        throw TransferException(data['error'] as String);
      }

      throw TransferException(
        isTransfer
            ? 'Transfer status is unknown. '
                  'Check status before retrying.'
            : 'Unable to connect to the server.',
        statusUnknown: isTransfer,
      );
    }
  }

  Future<List<BeneficiaryModel>> getBeneficiaries(String uid) async {
    if (_auth.currentUser?.uid != uid) {
      throw const TransferException('Invalid user session.');
    }

    final beneficiaries = await _beneficiaryRepository
        .watchBeneficiaries(uid)
        .first;

    if (_auth.currentUser?.uid != uid) {
      throw const TransferException('Your login session has changed.');
    }

    return beneficiaries
        .where(
          (payee) =>
              payee.bankName.trim().toLowerCase() == 'finetech demo' &&
              RegExp(r'^FT[A-F0-9]{22}$').hasMatch(payee.accountNumber),
        )
        .toList(growable: false);
  }

  Future<String> getMyTransferCode({
    bool publishQrName = false,
    String? expectedUid,
  }) async {
    final data = await _request({
      'action': 'myCode',
      if (publishQrName) 'publishQrName': true,
    }, expectedUid: expectedUid);

    final code = data['transferCode'];

    if (code is! String || code.isEmpty) {
      throw const TransferException('Unable to generate transfer code.');
    }

    return code;
  }

  Future<BeneficiaryModel> resolveQrRecipient(
    String uid,
    String code, {
    bool isManualTransfer = false,
  }) async {
    _checkUid(uid);
    if (!RegExp(r'^FT[A-F0-9]{22}$').hasMatch(code) || code.length != 24) {
      throw const TransferException('Invalid payment code.');
    }
    final data = await _request({
      'action': 'resolveQrRecipient',
      'transferCode': code,
    }, expectedUid: uid);
    _checkUid(uid);
    final name = data['recipientName'];
    if (data['transferCode'] != code ||
        data['currency'] != 'PKR' ||
        name is! String ||
        name.trim().isEmpty) {
      throw const TransferException('Invalid recipient response.');
    }
    return BeneficiaryModel(
      id: code,
      ownerUid: uid,
      name: name,
      bankName: 'FineTech Demo',
      accountNumber: code,
      isQrPayment: !isManualTransfer,
      isManualTransfer: isManualTransfer,
    );
  }

  Future<TransferModel> sendMoney({
    required BeneficiaryModel beneficiary,
    required int amount,
    required String requestId,
    required String pin,
  }) async {
    if (!RegExp(r'^[0-9]{6}$').hasMatch(pin)) {
      throw const TransferException('Enter a valid 6-digit transaction PIN.');
    }
    final uid = beneficiary.ownerUid;
    _checkUid(uid);
    if (_sending) {
      throw const TransferException(
        'A transfer is already being processed.',
        statusUnknown: true,
      );
    }
    _sending = true;
    try {
      final pending = PendingTransfer(
        requestId: requestId,
        beneficiary: beneficiary,
        amount: amount,
      );
      final existing = await loadPending(uid);
      if (existing != null && !existing.matches(pending)) {
        throw const TransferException(
          'Resolve the previous transfer first.',
          statusUnknown: true,
        );
      }
      if (existing == null) {
        await _storage.write(
          key: _pendingKey(uid),
          value: jsonEncode(pending.toJson()),
        );
      }
      _checkUid(uid);
      try {
        final data = await _request(
          {
            'action': beneficiary.isManualTransfer
                ? 'accountTransfer'
                : beneficiary.isQrPayment
                    ? 'qrTransfer'
                    : 'transfer',
            'beneficiaryId': beneficiary.id,
            'expectedRecipientCode': beneficiary.accountNumber,
            'amount': amount,
            'requestId': requestId,
            'pin': pin,
          },
          isTransfer: true,
          expectedUid: uid,
        );
        if (data['status'] == 'cancelled') {
          await acknowledgeTransfer(uid, requestId);
          throw const TransferCancelledException();
        }
        if (data['status'] != 'completed') {
          throw const TransferException(
            'Unable to confirm transfer. Check status.',
            statusUnknown: true,
          );
        }
        return TransferModel.fromJson(data);
      } on TransferException catch (e) {
        if (!e.statusUnknown && existing == null) {
          await acknowledgeTransfer(uid, requestId);
        }
        rethrow;
      }
    } on TransferCancelledException {
      rethrow;
    } on TransferException {
      rethrow;
    } catch (_) {
      throw const TransferException(
        'Unable to confirm or save transfer. Check status.',
        statusUnknown: true,
      );
    } finally {
      _sending = false;
    }
  }

  Future<TransferModel?> checkStatus(
    String requestId, {
    required String uid,
  }) async {
    final data = await _request({
      'action': 'status',
      'requestId': requestId,
    }, expectedUid: uid);
    if (data['status'] == 'not_found') return null;
    if (data['status'] == 'cancelled') {
      await acknowledgeTransfer(uid, requestId);
      throw const TransferCancelledException();
    }
    if (data['status'] != 'completed') {
      throw const TransferException(
        'Transfer status is not confirmed.',
        statusUnknown: true,
      );
    }
    return TransferModel.fromJson(data);
  }

  Future<TransferModel?> cancelPending(
    String requestId, {
    required String uid,
  }) async {
    final data = await _request(
      {'action': 'cancelTransfer', 'requestId': requestId},
      expectedUid: uid,
      isTransfer: true,
    );
    if (data['status'] == 'cancelled') {
      await acknowledgeTransfer(uid, requestId);
      return null;
    }
    if (data['status'] != 'completed') {
      throw const TransferException(
        'Cancellation not confirmed. Check status.',
        statusUnknown: true,
      );
    }
    return TransferModel.fromJson(data);
  }
}
