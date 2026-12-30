part of 'auth_bloc.dart';

@immutable
abstract class AuthState {}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthTotpVerifying extends AuthState {}

class AuthRestoringAccount extends AuthState {}

class AuthTotpRequired extends AuthState {
  AuthTotpRequired();
}

class AuthPendingDeletion extends AuthState {
  final DateTime? deletionScheduledAt;
  final bool requireTotp;

  AuthPendingDeletion({
    required this.deletionScheduledAt,
    required this.requireTotp,
  });
}

class AuthAuthenticated extends AuthState {
  final String? keySession;
  final bool accountBanned;
  final bool restored;
  final String? message;

  AuthAuthenticated({
    this.keySession,
    this.accountBanned = false,
    this.restored = false,
    this.message,
  });
}

class AuthUnauthenticated extends AuthState {}

class AuthRequireTotp extends AuthState {}

class AuthFailure extends AuthState {
  final String error;

  AuthFailure({required this.error});
}
