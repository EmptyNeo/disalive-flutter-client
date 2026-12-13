import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/domain/models/ice_event.dart';

abstract class IceEventRepository {
  Future<Either<Failure, IceEventStateResponse>> getState();

  Future<Either<Failure, IceEventClickResult>> click(int eventId);

  Future<Either<Failure, IceEventLeaderboardPage>> getLeaderboard({
    required int eventId,
    int page = 1,
    int limit = 25,
  });

  Future<Either<Failure, AvatarDecoration?>> equipReward(int eventId);

  Future<Either<Failure, IceEventSnowballResult>> throwSnowball({
    required int eventId,
    required int targetUserId,
  });

  Future<Either<Failure, IceEventSelfShieldResult>> activateSelfShield(
    int eventId,
  );

  Future<Either<Failure, IceEventAutoClickResult>> activateAutoClick(
    int eventId,
  );
}
