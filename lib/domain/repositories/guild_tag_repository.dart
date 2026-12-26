import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/guild_tag_badge.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/guild_tag.dart';

abstract class GuildTagRepository {
  Future<Either<Failure, ServerGuildTagResponse>> getServerTag(int serverId);

  Future<Either<Failure, GuildTagServerCard>> getServerCard(int serverId);

  Future<Either<Failure, GuildTag?>> saveServerTag({
    required int serverId,
    String? tag,
    required GuildTagBadge badge,
    required String color,
  });

  Future<Either<Failure, UserGuildTagsResult>> getUserTags({
    int? userId,
    bool forceRefresh = false,
  });

  Future<Either<Failure, UserGuildTagsResult>> equipUserTag(int? serverId);

  UserGuildTagsResult? getCachedUserTags();

  void clearCache();
}
