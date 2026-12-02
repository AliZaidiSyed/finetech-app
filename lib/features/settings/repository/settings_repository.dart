import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/shared_preferences/app_preferences.dart';

import '../../transaction_pin/repository/pin_repository.dart';

class SettingsException implements Exception {
  final String message;

  const SettingsException(this.message);

  @override
  String toString() => message;
}

class SettingsRepository {
  final FirebaseAuth _auth;
  final PinRepository _pinRepository;
  final AppPreferences _preferences;

  SettingsRepository(this._auth, this._pinRepository, this._preferences);

  String? get currentUserId => _auth.currentUser?.uid;

  Stream<String?> get authUserIds =>
      _auth.authStateChanges().map((user) => user?.uid).distinct();

  User _requireUser(String userId) {
    final user = _auth.currentUser;

    if (user == null || userId.isEmpty || user.uid != userId) {
      throw const SettingsException(
        'Your session has changed. Please login again.',
      );
    }

    return user;
  }

  Future<bool> getHideBalance() async {
    try {
      return await _preferences.getHideBalance();
    } catch (_) {
      throw const SettingsException('Unable to load application preferences.');
    }
  }

  Future<void> setHideBalance(bool value) async {
    try {
      await _preferences.setHideBalance(value);
    } catch (_) {
      throw const SettingsException('Unable to save balance preference.');
    }
  }

  Future<TransactionPinStatus> getPinStatus(String userId) async {
    _requireUser(userId);

    try {
      final status = await _pinRepository.getPinStatus();

      _requireUser(userId);

      return status;
    } on PinException catch (e) {
      throw SettingsException(e.message);
    } on SettingsException {
      rethrow;
    } catch (_) {
      throw const SettingsException('Unable to load transaction PIN settings.');
    }
  }

  static String? validateNewPassword(String value) {
    if (value.length < 8) {
      return 'Password must contain at least 8 characters.';
    }

    if (value.length > 128) {
      return 'Password cannot exceed 128 characters.';
    }

    if (value.trim().isEmpty) {
      return 'Password cannot contain only spaces.';
    }

    return null;
  }

  Future<void> changePassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final user = _requireUser(userId);

    final email = user.email;

    final hasPasswordProvider = user.providerData.any(
      (provider) => provider.providerId == 'password',
    );

    if (email == null || email.isEmpty || !hasPasswordProvider) {
      throw const SettingsException(
        'Email/password authentication is required.',
      );
    }

    if (currentPassword.isEmpty) {
      throw const SettingsException('Enter your current password.');
    }

    final validationError = validateNewPassword(newPassword);

    if (validationError != null) {
      throw SettingsException(validationError);
    }

    if (newPassword != confirmPassword) {
      throw const SettingsException('New passwords do not match.');
    }

    if (currentPassword == newPassword) {
      throw const SettingsException('New password must be different.');
    }

    bool updateStarted = false;

    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );

      await user.reauthenticateWithCredential(credential);

      final verifiedUser = _requireUser(userId);

      updateStarted = true;

      await verifiedUser.updatePassword(newPassword);

      _requireUser(userId);
    } on SettingsException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          throw const SettingsException('Current password is incorrect.');

        case 'weak-password':
        case 'password-does-not-meet-requirements':
          throw const SettingsException('Choose a stronger password.');

        case 'requires-recent-login':
          throw const SettingsException(
            'Please verify your current password again.',
          );

        case 'too-many-requests':
          throw const SettingsException(
            'Too many attempts. Please try again later.',
          );

        case 'network-request-failed':
          throw SettingsException(
            updateStarted
                ? 'Unable to confirm password change. '
                      'Check your login before trying again.'
                : 'Please check your internet connection.',
          );

        case 'user-disabled':
        case 'user-not-found':
        case 'user-token-expired':
        case 'invalid-user-token':
          throw const SettingsException(
            'Your session is unavailable. Please login again.',
          );

        default:
          throw const SettingsException('Unable to confirm password change.');
      }
    } catch (_) {
      throw const SettingsException(
        'Unable to confirm password change. '
        'Please check your login before retrying.',
      );
    }
  }
}
