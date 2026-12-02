import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/supabase_setup/supabase_initializer.dart';

import '../model/pin_recovery_model.dart';

class PinRecoveryException implements Exception {
  final String message;

  final bool emailVerificationRequired;

  final bool outcomeUnknown;

  const PinRecoveryException(
    this.message, {
    this.emailVerificationRequired = false,
    this.outcomeUnknown = false,
  });

  @override
  String toString() => message;
}

class PinRecoveryRepository {
  final Dio _dio;
  final FirebaseAuth _auth;
  final String _publishableKey;

  PinRecoveryRepository(this._dio, this._auth, this._publishableKey);

  String get _endpoint =>
      '${SupabaseInitializer.supabaseUrl}'
      '/functions/v1/finetech-transfer';

  String? get currentUserId => _auth.currentUser?.uid;

  User _requireUser(String userId) {
    final user = _auth.currentUser;

    if (user == null || userId.isEmpty || user.uid != userId) {
      throw const PinRecoveryException('Please login again.');
    }

    return user;
  }

  void _checkSession(User user) {
    final currentUser = _auth.currentUser;

    if (currentUser == null ||
        currentUser.uid != user.uid ||
        currentUser.email != user.email) {
      throw const PinRecoveryException(
        'Your session has changed. Please login again.',
      );
    }
  }

  PinRecoveryException _authError(FirebaseAuthException error) {
    switch (error.code) {
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return const PinRecoveryException('Incorrect account password.');

      case 'too-many-requests':
        return const PinRecoveryException(
          'Too many attempts. Try again later.',
        );

      case 'network-request-failed':
        return const PinRecoveryException(
          'Please check your internet connection.',
        );

      case 'user-disabled':
        return const PinRecoveryException('This account is disabled.');

      case 'user-not-found':
      case 'user-token-expired':
      case 'requires-recent-login':
        return const PinRecoveryException('Please login again.');

      default:
        return const PinRecoveryException('Account verification failed.');
    }
  }

  Future<User> _reauthenticate({
    required String userId,
    required String password,
    bool requireVerifiedEmail = true,
  }) async {
    final user = _requireUser(userId);
    final email = user.email;

    if (email == null || email.isEmpty) {
      throw const PinRecoveryException('Email authentication is required.');
    }

    if (password.isEmpty) {
      throw const PinRecoveryException('Enter your account password.');
    }

    try {
      _checkSession(user);

      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );

      await user.reauthenticateWithCredential(credential);

      _checkSession(user);

      await user.reload();

      final refreshedUser = _requireUser(userId);

      if (refreshedUser.email != email) {
        throw const PinRecoveryException(
          'Your email has changed. Please login again.',
        );
      }

      if (requireVerifiedEmail && !refreshedUser.emailVerified) {
        throw const PinRecoveryException(
          'Verify your registered email before '
          'resetting your PIN.',
          emailVerificationRequired: true,
        );
      }

      final token = await refreshedUser.getIdToken(true);

      if (token == null || token.isEmpty) {
        throw const PinRecoveryException('Unable to authenticate user.');
      }

      _checkSession(refreshedUser);

      return refreshedUser;
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    }
  }

  Future<Map<String, dynamic>> _request(
    Map<String, dynamic> body, {
    required User user,
  }) async {
    _checkSession(user);

    String? token;

    try {
      token = await user.getIdToken();
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    }

    if (token == null || token.isEmpty) {
      throw const PinRecoveryException('Unable to authenticate user.');
    }

    _checkSession(user);

    final isReset = body['action'] == 'resetPin';

    try {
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
          receiveTimeout: const Duration(seconds: 60),
          validateStatus: (status) =>
              status != null && status >= 200 && status < 300,
        ),
      );

      try {
        _checkSession(user);
      } on PinRecoveryException {
        throw const PinRecoveryException(
          'Your session has changed. Please login again.',
          outcomeUnknown: true,
        );
      }

      if (response.data is! Map) {
        throw const PinRecoveryException(
          'Invalid recovery response.',
          outcomeUnknown: true,
        );
      }

      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;

      if (status != null &&
          status >= 400 &&
          status < 500 &&
          status != 408 &&
          data is Map &&
          data['error'] is String) {
        final message = data['error'] as String;

        throw PinRecoveryException(
          message,

          emailVerificationRequired:
              status == 403 &&
              message.toLowerCase().contains('verify your registered email'),

          outcomeUnknown: isReset && status == 409,
        );
      }

      if (!isReset && status == 503 && data is Map && data['error'] is String) {
        throw PinRecoveryException(
          data['error'] as String,
          outcomeUnknown: true,
        );
      }

      throw PinRecoveryException(
        isReset
            ? 'PIN reset could not be confirmed. '
                  'Request a new recovery code if needed.'
            : 'OTP request could not be confirmed. '
                  'Wait one minute before trying again.',

        outcomeUnknown: true,
      );
    }
  }

  Future<bool> sendVerificationEmail({
    required String userId,
    required String password,
  }) async {
    final user = await _reauthenticate(
      userId: userId,
      password: password,
      requireVerifiedEmail: false,
    );

    if (user.emailVerified) {
      return false;
    }

    try {
      _checkSession(user);

      await user.sendEmailVerification();

      _checkSession(user);

      return true;
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    }
  }

  Future<PinRecoveryModel> requestPinReset({
    required String userId,
    required String password,
  }) async {
    final user = await _reauthenticate(userId: userId, password: password);

    final data = await _request({'action': 'requestPinReset'}, user: user);

    try {
      return PinRecoveryModel.fromJson(data);
    } catch (_) {
      throw const PinRecoveryException(
        'Unable to confirm the recovery request. '
        'Wait one minute before requesting another code.',
        outcomeUnknown: true,
      );
    }
  }

  Future<PinRecoveryModel> resendOtp({
    required String userId,
    required String password,
  }) => requestPinReset(userId: userId, password: password);

  Future<void> resetPin({
    required String userId,
    required String challengeId,
    required String otp,
    required String newPin,
    required String confirmPin,
    required String password,
  }) async {
    if (!RegExp(r'^[0-9]{8}$').hasMatch(otp)) {
      throw const PinRecoveryException(
        'Enter the 8-digit email verification code.',
      );
    }

    if (!RegExp(r'^[0-9]{6}$').hasMatch(newPin)) {
      throw const PinRecoveryException(
        'Enter a valid 6-digit transaction PIN.',
      );
    }

    if (newPin != confirmPin) {
      throw const PinRecoveryException('New PINs do not match.');
    }

    final user = await _reauthenticate(userId: userId, password: password);

    final data = await _request({
      'action': 'resetPin',
      'challengeId': challengeId,
      'otp': otp,
      'newPin': newPin,
      'confirmPin': confirmPin,
    }, user: user);

    if (data['success'] != true) {
      throw const PinRecoveryException(
        'PIN reset could not be confirmed.',
        outcomeUnknown: true,
      );
    }
  }
}
