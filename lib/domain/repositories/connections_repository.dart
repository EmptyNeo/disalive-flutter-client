import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/connection_platform_info.dart';
import 'package:disalive/domain/models/connections_list_result.dart';
import 'package:disalive/domain/models/user_connection.dart';

abstract class ConnectionsRepository {
  Future<Either<Failure, ConnectionsListResult>> getConnections({
    int? userId,
    bool forceRefresh = false,
  });

  Future<Either<Failure, ConnectionAuthorizeResult>> authorizeConnection(
    String platform,
  );

  Future<Either<Failure, UserConnection>> updateConnectionVisibility({
    required int id,
    required bool showOnProfile,
  });

  Future<Either<Failure, int>> deleteConnection(int id);

  List<UserConnection>? getCachedConnections({int? userId});

  List<ConnectionPlatformInfo>? getCachedPlatforms();

  void clearCache({int? userId});
}
