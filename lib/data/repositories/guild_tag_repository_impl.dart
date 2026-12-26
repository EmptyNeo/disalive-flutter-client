import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/enums/guild_tag_badge.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/guild_tag.dart';
import 'package:disalive/domain/repositories/guild_tag_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';

class GuildTagRepositoryImpl implements GuildTagRepository {
  GuildTagRepositoryImpl(this._httpClient);

  final HttpClientService _httpClient;
  UserGuildTagsResult? _currentUserCache;

  @override
  UserGuildTagsResult? getCachedUserTags() => _currentUserCache;

  @override
  void clearCache() {
    _currentUserCache = null;
  }

  @override
  Future<Either<Failure, ServerGuildTagResponse>> getServerTag(
    int serverId,
  ) async {
    return _httpClient.postFormData<ServerGuildTagResponse>(
      endpoint: 'servers/guildTag.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'get',
        'serverId': serverId.toString(),
      },
      fromJson: (json) => ServerGuildTagResponse.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }

  @override
  Future<Either<Failure, GuildTagServerCard>> getServerCard(
    int serverId,
  ) async {
    return _httpClient.postFormData<GuildTagServerCard>(
      endpoint: 'servers/guildTag.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'card',
        'serverId': serverId.toString(),
      },
      fromJson: (json) {
        final map = Map<String, dynamic>.from(json as Map);
        final rawCard = map['card'];
        if (rawCard is Map) {
          return GuildTagServerCard.fromMap(
            Map<String, dynamic>.from(rawCard),
          );
        }
        return GuildTagServerCard.fromMap(map);
      },
    );
  }

  @override
  Future<Either<Failure, GuildTag?>> saveServerTag({
    required int serverId,
    String? tag,
    required GuildTagBadge badge,
    required String color,
  }) async {
    final result = await _httpClient.postFormData<GuildTag?>(
      endpoint: 'servers/guildTag.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'save',
        'serverId': serverId.toString(),
        'tag': tag?.trim() ?? '',
        'badge': badge.value,
        'color': color.trim(),
      },
      fromJson: (json) {
        if (json is Map) {
          final rawTag = json['serverTag'];
          if (rawTag is Map) {
            return GuildTag.fromMap(Map<String, dynamic>.from(rawTag));
          }
        }
        return null;
      },
    );

    return result.map((savedTag) {
      _syncSavedTagInCache(serverId, savedTag);
      return savedTag;
    });
  }

  @override
  Future<Either<Failure, UserGuildTagsResult>> getUserTags({
    int? userId,
    bool forceRefresh = false,
  }) async {
    if (userId == null && !forceRefresh && _currentUserCache != null) {
      return Right(_currentUserCache!);
    }

    final result = await _httpClient.postFormData<UserGuildTagsResult>(
      endpoint: 'users/guildTag.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'get',
        if (userId != null) 'userId': userId.toString(),
      },
      fromJson: (json) => UserGuildTagsResult.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );

    return result.map((data) {
      if (userId == null) {
        _currentUserCache = data;
      }
      return data;
    });
  }

  @override
  Future<Either<Failure, UserGuildTagsResult>> equipUserTag(
    int? serverId,
  ) async {
    final targetId = (serverId != null && serverId > 0) ? serverId : 0;
    final result = await _httpClient.postFormData<UserGuildTagsResult>(
      endpoint: 'users/guildTag.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'equip',
        'serverId': targetId.toString(),
      },
      fromJson: (json) => UserGuildTagsResult.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );

    return result.map((data) {
      if (_currentUserCache != null) {
        _currentUserCache = _currentUserCache!.copyWith(
          activeTag: data.activeTag,
          clearActiveTag: data.activeTag == null,
          activeServerId: data.activeServerId,
          clearActiveServerId: data.activeServerId == null,
        );
      }
      return _currentUserCache ?? data;
    });
  }

  void _syncSavedTagInCache(int serverId, GuildTag? savedTag) {
    final cache = _currentUserCache;
    if (cache == null) return;

    final updatedAvailable = List<GuildTag>.from(cache.availableTags);
    final index = updatedAvailable.indexWhere((t) => t.serverId == serverId);

    if (savedTag == null) {
      if (index != -1) {
        updatedAvailable.removeAt(index);
      }
      final wasActive = cache.activeServerId == serverId;
      _currentUserCache = cache.copyWith(
        availableTags: updatedAvailable,
        clearActiveTag: wasActive,
        clearActiveServerId: wasActive,
      );
    } else {
      if (index != -1) {
        updatedAvailable[index] = savedTag;
      } else {
        updatedAvailable.add(savedTag);
      }
      final isActive = cache.activeServerId == serverId;
      _currentUserCache = cache.copyWith(
        availableTags: updatedAvailable,
        activeTag: isActive ? savedTag : null,
      );
    }
  }
}
