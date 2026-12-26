import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/connection_platform_info.dart';
import 'package:disalive/domain/models/connections_list_result.dart';
import 'package:disalive/domain/models/user_connection.dart';
import 'package:disalive/domain/repositories/connections_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/presentation/utils/data_parser.dart';

class ConnectionsRepositoryImpl implements ConnectionsRepository {
  ConnectionsRepositoryImpl(this._httpClient);

  final HttpClientService _httpClient;

  // Ключ null — список текущего пользователя, int — конкретный userId.
  final Map<int?, List<UserConnection>> _connectionsCache = {};
  List<ConnectionPlatformInfo>? _platformsCache;

  @override
  List<UserConnection>? getCachedConnections({int? userId}) {
    final cached = _connectionsCache[userId];
    return cached == null ? null : List<UserConnection>.unmodifiable(cached);
  }

  @override
  List<ConnectionPlatformInfo>? getCachedPlatforms() {
    final cached = _platformsCache;
    return cached == null
        ? null
        : List<ConnectionPlatformInfo>.unmodifiable(cached);
  }

  @override
  void clearCache({int? userId}) {
    if (userId == null) {
      _connectionsCache.clear();
      _platformsCache = null;
    } else {
      _connectionsCache.remove(userId);
    }
  }

  @override
  Future<Either<Failure, ConnectionsListResult>> getConnections({
    int? userId,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _connectionsCache.containsKey(userId)) {
      return Right(
        ConnectionsListResult(
          connections: List<UserConnection>.unmodifiable(
            _connectionsCache[userId]!,
          ),
          platforms: userId == null
              ? List<ConnectionPlatformInfo>.unmodifiable(
                  _platformsCache ?? const [],
                )
              : const [],
        ),
      );
    }

    final result = await _httpClient.postFormData<ConnectionsListResult>(
      endpoint: 'connections/get.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: userId != null ? {'userId': userId.toString()} : null,
      fromJson: (json) => ConnectionsListResult.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );

    return result.map((listResult) {
      _connectionsCache[userId] = List<UserConnection>.from(
        listResult.connections,
      );
      if (listResult.platforms.isNotEmpty) {
        _platformsCache = List<ConnectionPlatformInfo>.from(
          listResult.platforms,
        );
      }
      return listResult;
    });
  }

  @override
  Future<Either<Failure, ConnectionAuthorizeResult>> authorizeConnection(
    String platform,
  ) async {
    return _httpClient.postFormData<ConnectionAuthorizeResult>(
      endpoint: 'connections/authorize.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'platform': platform,
        'returnTarget': 'mobile',
      },
      fromJson: (json) => ConnectionAuthorizeResult.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }

  @override
  Future<Either<Failure, UserConnection>> updateConnectionVisibility({
    required int id,
    required bool showOnProfile,
  }) async {
    final result = await _httpClient.postFormData<UserConnection>(
      endpoint: 'connections/update.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'id': id.toString(),
        'showOnProfile': showOnProfile ? '1' : '0',
      },
      fromJson: (json) {
        final map = Map<String, dynamic>.from(json as Map);
        final rawConn = map['connection'];
        if (rawConn is Map) {
          return UserConnection.fromMap(Map<String, dynamic>.from(rawConn));
        }
        return UserConnection.fromMap(map);
      },
    );

    return result.map((updated) {
      _syncUpdatedInCache(updated);
      return updated;
    });
  }

  @override
  Future<Either<Failure, int>> deleteConnection(int id) async {
    final result = await _httpClient.postFormData<int>(
      endpoint: 'connections/delete.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: {'id': id.toString()},
      fromJson: (json) {
        if (json is Map) {
          return DataParser.parseInt(json['id']) ?? id;
        }
        return id;
      },
    );

    return result.map((deletedId) {
      _removeFromCache(deletedId);
      return deletedId;
    });
  }

  void _syncUpdatedInCache(UserConnection updated) {
    for (final entry in _connectionsCache.entries) {
      final list = entry.value;
      final index = list.indexWhere((c) => c.id == updated.id);
      if (index != -1) {
        if (entry.key != null &&
            entry.key == updated.userId &&
            !updated.showOnProfile) {
          // Для кэша публичного профиля по userId оставляем/обновляем актуальный флаг,
          // а виджет профиля фильтрует showOnProfile == true.
          list[index] = updated;
        } else {
          list[index] = updated;
        }
      }
    }
  }

  void _removeFromCache(int deletedId) {
    for (final list in _connectionsCache.values) {
      list.removeWhere((c) => c.id == deletedId);
    }
  }
}
