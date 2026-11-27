import 'package:dartz/dartz.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/entity_access.dart';
import 'package:disalive/domain/models/entity_ban.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/repositories/chat_repository.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/domain/repositories/members_repository.dart';

EntityAccess? cachedEntityAccess(EntityKey key) {
  EntityBan? ban;
  var known = false;
  if (key.entityType == EntityType.server &&
      sl.isRegistered<ServerRepository>()) {
    final server = sl<ServerRepository>().getByIdCached(key.entityId);
    known = server?.hasBanInfo == true || server?.ban != null;
    ban = server?.ban;
  } else if (key.entityType == EntityType.chat &&
      sl.isRegistered<ChatRepository>()) {
    final repository = sl<ChatRepository>();
    final current = repository.getCurrentChat();
    final chat =
        repository.getCached().where((c) => c.id == key.entityId).firstOrNull ??
        (current?.id == key.entityId ? current : null);
    known = chat?.hasBanInfo == true || chat?.ban != null;
    ban = chat?.ban;
  }
  return known
      ? EntityAccess(
          banned: ban?.isActive == true,
          banReason: ban?.reason,
          banExpiresAt: ban?.expiresAt,
        )
      : null;
}

Future<Either<Failure, EntityAccess>> resolveEntityAccess(EntityKey key) async {
  final cached = cachedEntityAccess(key);
  if (cached != null) return Right(cached);
  final result = await sl<MembersRepository>().checkAccess(key);
  final latest = cachedEntityAccess(key);
  if (latest != null) return Right(latest);
  result.fold((_) {}, (access) {
    final ban = access.banned
        ? EntityBan(reason: access.banReason, expiresAt: access.banExpiresAt)
        : null;
    if (key.entityType == EntityType.server &&
        sl.isRegistered<ServerRepository>()) {
      final repository = sl<ServerRepository>();
      repository.updateCache([
        for (final server in repository.getCached())
          server.id == key.entityId
              ? server.copyWith(
                  ban: ban,
                  clearBan: !access.banned,
                  hasBanInfo: true,
                )
              : server,
      ]);
    } else if (key.entityType == EntityType.chat &&
        sl.isRegistered<ChatRepository>()) {
      final repository = sl<ChatRepository>();
      final chats = repository.getCached();
      final index = chats.indexWhere((c) => c.id == key.entityId);
      if (index != -1) {
        chats[index] = chats[index].copyWith(
          ban: ban,
          clearBan: !access.banned,
          hasBanInfo: true,
        );
      }
      final current = repository.getCurrentChat();
      if (current?.id == key.entityId) {
        repository.setCurrentChat(
          current!.copyWith(
            ban: ban,
            clearBan: !access.banned,
            hasBanInfo: true,
          ),
        );
      }
    }
  });
  return result;
}
