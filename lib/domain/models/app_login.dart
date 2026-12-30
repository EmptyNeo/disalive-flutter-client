// lib/domain/models/app_login.dart

class AppLogin {
  bool requireTotp;
  String keySession;
  bool accountBanned;
  bool pendingDeletion;
  DateTime? deletionScheduledAt;
  bool restored;
  String? message;

  AppLogin({
    required this.requireTotp,
    required this.keySession,
    this.accountBanned = false,
    this.pendingDeletion = false,
    this.deletionScheduledAt,
    this.restored = false,
    this.message,
  });
}
