// lib/domain/failures/failures.dart
abstract class Failure {
  final String message;

  const Failure(this.message);
}

class NetworkFailure extends Failure {
  const NetworkFailure() : super('Отсутствует интернет-соединение.');
}

class ServerFailure extends Failure {
  const ServerFailure([String? message])
    : super(message ?? 'Ошибка сервера. Попробуйте позже.');
}

class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure() : super('Сессия истекла. Войдите заново.');
}

class AccountBannedFailure extends Failure {
  const AccountBannedFailure(super.message);
}

class AccountDeletedFailure extends Failure {
  const AccountDeletedFailure(super.message, {this.code});

  final String? code;
}

class EntityBannedFailure extends Failure {
  const EntityBannedFailure(super.message, {this.reason, this.expiresAt});

  final String? reason;
  final String? expiresAt;
}

class ClientFailure extends Failure {
  ClientFailure(super.message);
}

class CacheFailure extends Failure {
  const CacheFailure([String? message])
    : super(message ?? 'Cache error occurred');
}

class ParsingFailure extends Failure {
  const ParsingFailure([String? message])
    : super(message ?? 'Ошибка обработки данных');
}

class ValidationFailure extends Failure {
  final Map<dynamic, dynamic> errors;

  const ValidationFailure(this.errors) : super('Ошибка валидации данных');
}

class RateLimitFailure extends Failure {
  final int? retryAfterMs;
  final Map<dynamic, dynamic>? errors;

  const RateLimitFailure(super.message, {this.retryAfterMs, this.errors});
}

class ConflictFailure extends Failure {
  const ConflictFailure(super.message, {this.errors});

  final Map<dynamic, dynamic>? errors;
}

class FrozenFailure extends Failure {
  const FrozenFailure(
    super.message, {
    this.reason,
    this.frozenUntil,
    this.fatiguedUntil,
    this.frozenBy,
    this.remainingMs,
  });

  final String? reason;
  final DateTime? frozenUntil;
  final DateTime? fatiguedUntil;
  final String? frozenBy;
  final int? remainingMs;

  bool get isFatigued =>
      reason?.toUpperCase() == 'FATIGUED' || fatiguedUntil != null;
}
