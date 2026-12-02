import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PinException implements Exception {
  final String message;

  const PinException(this.message);

  @override
  String toString() => message;
}

class TransactionPinStatus {
  final bool hasPin;
  final bool isLocked;
  final int lockedUntil;

  const TransactionPinStatus({
    required this.hasPin,
    required this.isLocked,
    required this.lockedUntil,
  });

  factory TransactionPinStatus.fromJson(Map<String, dynamic> json) {
    if (json['hasPin'] is! bool ||
        json['isLocked'] is! bool ||
        json['lockedUntil'] is! num) {
      throw const PinException('Invalid PIN status response.');
    }

    return TransactionPinStatus(
      hasPin: json['hasPin'] as bool,
      isLocked: json['isLocked'] as bool,
      lockedUntil: (json['lockedUntil'] as num).toInt(),
    );
  }
}

class PinRepository {
  final Dio _dio;
  final FirebaseAuth _auth;
  final String _publishableKey;

  PinRepository(this._dio, this._auth, this._publishableKey);

  static const String _endpoint =
      'https://zhpasjwmepagkzveumwj.supabase.co'
      '/functions/v1/finetech-transfer';

  User _requireUser() {
    final user = _auth.currentUser;

    if (user == null) {
      throw const PinException('Please login first.');
    }

    return user;
  }

  void _checkSession(User user) {
    if (_auth.currentUser?.uid != user.uid) {
      throw const PinException('Your session has changed. Please login again.');
    }
  }

  Future<Map<String, dynamic>> _request(
    Map<String, dynamic> body, {
    required User user,
  }) async {
    try {
      _checkSession(user);

      final token = await user.getIdToken();

      if (token == null || token.isEmpty) {
        throw const PinException('Unable to authenticate user.');
      }

      _checkSession(user);

      final response = await _dio.post(
        _endpoint,
        data: body,
        options: Options(
          contentType: Headers.jsonContentType,
          headers: {
            'Authorization': 'Bearer $token',
            'apikey': _publishableKey,
          },
          followRedirects: false,
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );

      _checkSession(user);

      if (response.data is! Map) {
        throw const PinException('Invalid server response.');
      }

      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;

      if (status != null &&
          status >= 400 &&
          status < 500 &&
          data is Map &&
          data['error'] is String) {
        throw PinException(data['error'] as String);
      }

      throw const PinException(
        'Unable to confirm the operation. '
        'Check PIN status before trying again.',
      );
    } on FirebaseAuthException {
      throw const PinException('Authentication failed. Please login again.');
    }
  }

  Future<void> _reauthenticate(User user, String password) async {
    final email = user.email;

    if (email == null) {
      throw const PinException('Email authentication is required.');
    }

    try {
      _checkSession(user);

      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );

      await user.reauthenticateWithCredential(credential);

      _checkSession(user);

      await user.getIdToken(true);
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          throw const PinException('Incorrect account password.');

        case 'too-many-requests':
          throw const PinException('Too many attempts. Try again later.');

        case 'network-request-failed':
          throw const PinException('Please check your internet connection.');

        default:
          throw const PinException('Password verification failed.');
      }
    }
  }

  Future<TransactionPinStatus> getPinStatus() async {
    final user = _requireUser();

    final data = await _request({'action': 'pinStatus'}, user: user);

    return TransactionPinStatus.fromJson(data);
  }

  Future<void> createPin({
    required String pin,
    required String confirmPin,
    required String password,
  }) async {
    final user = _requireUser();

    await _reauthenticate(user, password);

    final result = await _request({
      'action': 'createPin',
      'pin': pin,
      'confirmPin': confirmPin,
    }, user: user);

    if (result['success'] != true) {
      throw const PinException('PIN creation could not be confirmed.');
    }
  }

  Future<void> changePin({
    required String oldPin,
    required String newPin,
    required String confirmPin,
    required String password,
  }) async {
    final user = _requireUser();

    await _reauthenticate(user, password);

    final result = await _request({
      'action': 'changePin',
      'oldPin': oldPin,
      'newPin': newPin,
      'confirmPin': confirmPin,
    }, user: user);

    if (result['success'] != true) {
      throw const PinException('PIN change could not be confirmed.');
    }
  }
}
