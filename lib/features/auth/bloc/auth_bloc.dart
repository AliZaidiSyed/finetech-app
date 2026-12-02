import 'dart:async';

import 'package:finetech_app/features/auth/repository/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _repository;

  StreamSubscription<User?>? _authSubscription;

  bool _operationRunning = false;
  bool _closing = false;

  static const String _resetMessage =
      'If an account exists for this email, '
      'a password reset link will be sent.';

  AuthBloc(this._repository) : super(const AuthState()) {
    on<AuthUserChanged>(_onUserChanged);
    on<LoginRequested>(_onLogin);
    on<SignupRequested>(_onSignup);
    on<PasswordResetRequested>(_onResetPassword);
    on<LogOutRequested>(_onLogout);

    _authSubscription = _repository.authStateChanges.listen(
      (user) {
        if (!isClosed && !_closing) {
          add(AuthUserChanged(user));
        }
      },
      onError: (Object error) {
        if (!isClosed && !_closing) {
          add(const AuthUserChanged(null));
        }
      },
    );
  }

  void _onUserChanged(AuthUserChanged event, Emitter<AuthState> emit) {
    if (_closing) return;

    emit(
      AuthState(
        status: event.user == null
            ? AuthStatus.unauthenticated
            : AuthStatus.authenticated,

        user: event.user,
        isLoading: _operationRunning,
      ),
    );
  }

  Future<void> _runOperation(
    Emitter<AuthState> emit, {
    required Future<void> Function() operation,
    required String failureMessage,
    String? successMessage,
    bool isPasswordReset = false,
  }) async {
    if (_closing || isClosed || _operationRunning) {
      return;
    }

    _operationRunning = true;

    emit(state.copyWith(isLoading: true));

    String? error;
    String? success;

    try {
      await operation();

      success = successMessage;
    } on FirebaseAuthException catch (e) {
      if (isPasswordReset && e.code == 'user-not-found') {
        success = _resetMessage;
      } else {
        error = _firebaseError(e);
      }
    } catch (_) {
      error = failureMessage;
    } finally {
      _operationRunning = false;

      if (!_closing && !isClosed && !emit.isDone) {
        emit(
          state.copyWith(
            isLoading: false,
            errorMessage: error,
            successMessage: success,
          ),
        );
      }
    }
  }

  Future<void> _onLogin(LoginRequested event, Emitter<AuthState> emit) async {
    if (state.status != AuthStatus.unauthenticated) {
      return;
    }

    await _runOperation(
      emit,

      operation: () =>
          _repository.login(email: event.email, password: event.password),

      failureMessage: 'Unable to login. Try again.',
    );
  }

  Future<void> _onSignup(SignupRequested event, Emitter<AuthState> emit) async {
    if (state.status != AuthStatus.unauthenticated) {
      return;
    }

    await _runOperation(
      emit,

      operation: () =>
          _repository.signup(email: event.email, password: event.password),

      failureMessage: 'Unable to create account.',
    );
  }

  Future<void> _onResetPassword(
    PasswordResetRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state.status != AuthStatus.unauthenticated) {
      return;
    }

    await _runOperation(
      emit,

      operation: () => _repository.resetPassword(event.email),
      successMessage: _resetMessage,
      isPasswordReset: true,
      failureMessage: 'Unable to request reset email.',
    );
  }

  Future<void> _onLogout(LogOutRequested event, Emitter<AuthState> emit) async {
    if (state.status != AuthStatus.authenticated) {
      return;
    }

    await _runOperation(
      emit,

      operation: _repository.logout,
      failureMessage: 'Logout failed. Try again.',
    );
  }

  String _firebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';

      case 'email-already-in-use':
        return 'This email is already registered.';

      case 'weak-password':
      case 'password-does-not-meet-requirements':
        return 'Please choose a stronger password.';

      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Incorrect email or password.';

      case 'too-many-requests':
        return 'Too many attempts. Try again later.';

      case 'network-request-failed':
        return 'Check your internet connection.';

      case 'operation-not-allowed':
        return 'Email/password login is not enabled.';

      case 'user-disabled':
        return 'Unable to access this account.';

      default:
        return 'Authentication failed. Try again.';
    }
  }

  @override
  Future<void> close() async {
    _closing = true;

    await _authSubscription?.cancel();

    return super.close();
  }
}
