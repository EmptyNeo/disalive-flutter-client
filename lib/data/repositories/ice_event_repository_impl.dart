import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/domain/models/ice_event.dart';
import 'package:disalive/domain/repositories/ice_event_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';

class IceEventRepositoryImpl implements IceEventRepository {
  IceEventRepositoryImpl(this._httpClient);

  final HttpClientService _httpClient;

  @override
  Future<Either<Failure, IceEventStateResponse>> getState() {
    return _httpClient.get<IceEventStateResponse>(
      endpoint: 'iceEvent/state.php',
      apiType: ApiType.v1,
      fromJson: (json) =>
          IceEventStateResponse.fromMap(Map<String, dynamic>.from(json as Map)),
    );
  }

  @override
  Future<Either<Failure, IceEventClickResult>> click(int eventId) {
    return _httpClient.postFormData<IceEventClickResult>(
      endpoint: 'iceEvent/click.php',
      apiType: ApiType.v1,
      data: {'eventId': eventId},
      fromJson: (json) =>
          IceEventClickResult.fromMap(Map<String, dynamic>.from(json as Map)),
    );
  }

  @override
  Future<Either<Failure, IceEventLeaderboardPage>> getLeaderboard({
    required int eventId,
    int page = 1,
    int limit = 25,
  }) {
    return _httpClient.get<IceEventLeaderboardPage>(
      endpoint: 'iceEvent/leaderboard.php',
      apiType: ApiType.v1,
      queryParams: {'eventId': eventId, 'page': page, 'limit': limit},
      fromJson: (json) => IceEventLeaderboardPage.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }

  @override
  Future<Either<Failure, AvatarDecoration?>> equipReward(int eventId) {
    return _httpClient.postFormData<AvatarDecoration?>(
      endpoint: 'iceEvent/equip.php',
      apiType: ApiType.v1,
      data: {'eventId': eventId},
      fromJson: (json) {
        if (json is Map) {
          final raw = json['avatarDecoration'];
          if (raw is Map) {
            return AvatarDecoration.fromMap(Map<String, dynamic>.from(raw));
          }
        }
        return null;
      },
    );
  }

  @override
  Future<Either<Failure, IceEventSnowballResult>> throwSnowball({
    required int eventId,
    required int targetUserId,
  }) {
    return _httpClient.postFormData<IceEventSnowballResult>(
      endpoint: 'iceEvent/snowball.php',
      apiType: ApiType.v1,
      data: {'eventId': eventId, 'targetUserId': targetUserId},
      fromJson: (json) => IceEventSnowballResult.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }

  @override
  Future<Either<Failure, IceEventSelfShieldResult>> activateSelfShield(
    int eventId,
  ) {
    return _httpClient.postFormData<IceEventSelfShieldResult>(
      endpoint: 'iceEvent/shield.php',
      apiType: ApiType.v1,
      data: {'eventId': eventId},
      fromJson: (json) => IceEventSelfShieldResult.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }

  @override
  Future<Either<Failure, IceEventAutoClickResult>> activateAutoClick(
    int eventId,
  ) {
    return _httpClient.postFormData<IceEventAutoClickResult>(
      endpoint: 'iceEvent/autoClick.php',
      apiType: ApiType.v1,
      data: {'eventId': eventId},
      fromJson: (json) => IceEventAutoClickResult.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }
}
