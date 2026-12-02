import 'package:equatable/equatable.dart';
import 'package:firebase_auth/firebase_auth.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [];
}

class LoginRequested extends AuthEvent {
  final String email;
  final String password;

  const LoginRequested({required this.email, required this.password});

  @override
  List<Object?> get props => [email, password];

  @override
  String toString() => 'LoginRequested';
}

class SignupRequested extends AuthEvent {
  final String email;
  final String password;

  const SignupRequested({required this.email, required this.password});

  @override
  List<Object?> get props => [email, password];

  @override
  String toString() => 'SignupRequested';
}

class PasswordResetRequested extends AuthEvent {
  final String email;

  const PasswordResetRequested(this.email);

  @override
  List<Object?> get props => [email];
}

class LogOutRequested extends AuthEvent {
  const LogOutRequested();
}

class AuthUserChanged extends AuthEvent {
  final User? user;

  const AuthUserChanged(this.user);

  @override
  List<Object?> get props => [user?.uid];
}
