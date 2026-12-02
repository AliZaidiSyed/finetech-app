import 'package:finetech_app/core/firebase_setup/firebase_auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  final FirebaseAuthService _authService;
  AuthRepository(this._authService);

  Stream<User?> get authStateChanges => _authService.authStateChanges;

  User? get currentUser => _authService.currentUser;

  Future<void> login({required String email, required String password}) async {
    await _authService.signIn(email: email.trim(), password: password);
  }

  Future<void> signup({required String email, required String password}) async {
    await _authService.signUp(email: email.trim(), password: password);
  }

  Future<void> resetPassword(String email) async {
    await _authService.sendPasswordResetEmail(email.trim());
  }

  Future<void> logout() async {
    await _authService.signOut();
  }
}
