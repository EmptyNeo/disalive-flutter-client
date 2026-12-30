import 'package:disalive/data/network/domain.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class AccountDeletionOwnedServer extends Equatable {
  const AccountDeletionOwnedServer({
    required this.id,
    required this.name,
    this.pathAvatar,
  });

  final int id;
  final String name;
  final String? pathAvatar;

  factory AccountDeletionOwnedServer.fromMap(Map<String, dynamic> map) {
    final rawAvatar = map['pathAvatar']?.toString().trim();
    final resolvedAvatar = (rawAvatar != null && rawAvatar.isNotEmpty)
        ? Domain.resolveImageUrl(rawAvatar)
        : null;
    return AccountDeletionOwnedServer(
      id: DataParser.parseInt(map['id']) ?? 0,
      name: map['name']?.toString() ?? 'Сервер',
      pathAvatar: (resolvedAvatar != null && resolvedAvatar.isNotEmpty)
          ? resolvedAvatar
          : null,
    );
  }

  @override
  List<Object?> get props => [id, name, pathAvatar];
}

class AccountDeletionStatus extends Equatable {
  const AccountDeletionStatus({
    required this.canDelete,
    this.ownedServers = const [],
    this.verificationMethod = 'email',
    this.gracePeriodDays = 7,
  });

  final bool canDelete;
  final List<AccountDeletionOwnedServer> ownedServers;
  final String verificationMethod; // 'totp' | 'email'
  final int gracePeriodDays;

  bool get isTotp => verificationMethod.toLowerCase() == 'totp';

  factory AccountDeletionStatus.fromMap(Map<String, dynamic> map) {
    final rawServers = map['ownedServers'];
    final servers = rawServers is List
        ? rawServers
              .whereType<Map>()
              .map(
                (item) => AccountDeletionOwnedServer.fromMap(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : const <AccountDeletionOwnedServer>[];

    return AccountDeletionStatus(
      canDelete: DataParser.parseBool(map['canDelete']) ?? servers.isEmpty,
      ownedServers: servers,
      verificationMethod:
          map['verificationMethod']?.toString().toLowerCase() ?? 'email',
      gracePeriodDays: DataParser.parseInt(map['gracePeriodDays']) ?? 7,
    );
  }

  @override
  List<Object?> get props => [
    canDelete,
    ownedServers,
    verificationMethod,
    gracePeriodDays,
  ];
}

class AccountDeletionRequestResult extends Equatable {
  const AccountDeletionRequestResult({
    this.deletionRequestedAt,
    this.deletionScheduledAt,
    this.gracePeriodDays = 7,
    this.message,
  });

  final DateTime? deletionRequestedAt;
  final DateTime? deletionScheduledAt;
  final int gracePeriodDays;
  final String? message;

  factory AccountDeletionRequestResult.fromMap(Map<String, dynamic> map) {
    return AccountDeletionRequestResult(
      deletionRequestedAt: parseUtcDateTime(map['deletionRequestedAt']),
      deletionScheduledAt: parseUtcDateTime(map['deletionScheduledAt']),
      gracePeriodDays: DataParser.parseInt(map['gracePeriodDays']) ?? 7,
      message: map['message']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
    deletionRequestedAt,
    deletionScheduledAt,
    gracePeriodDays,
    message,
  ];
}

/// Parses server UTC timestamps (`YYYY-MM-DD HH:MM:SS` or ISO-8601) into a UTC [DateTime].
DateTime? parseUtcDateTime(dynamic raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw.toUtc();
  final text = raw.toString().trim();
  if (text.isEmpty) return null;
  var normalized = text.contains(' ') && !text.contains('T')
      ? text.replaceFirst(' ', 'T')
      : text;
  final hasZone =
      normalized.endsWith('Z') ||
      normalized.endsWith('z') ||
      RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(normalized);
  if (!hasZone) {
    normalized = '${normalized}Z';
  }
  return DateTime.tryParse(normalized)?.toUtc();
}

/// Formats a UTC [DateTime] into local device time in readable Russian format.
String formatUtcToLocalRussian(DateTime utcDateTime) {
  const months = [
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];
  final local = utcDateTime.toLocal();
  String pad(int v) => v.toString().padLeft(2, '0');
  return '${local.day} ${months[local.month - 1]} ${local.year} в ${pad(local.hour)}:${pad(local.minute)}';
}
