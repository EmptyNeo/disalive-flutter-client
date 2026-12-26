import 'package:disalive/domain/models/connection_platform_info.dart';
import 'package:disalive/domain/models/user_connection.dart';
import 'package:equatable/equatable.dart';

class ConnectionsListResult extends Equatable {
  const ConnectionsListResult({
    this.connections = const [],
    this.platforms = const [],
  });

  final List<UserConnection> connections;
  final List<ConnectionPlatformInfo> platforms;

  factory ConnectionsListResult.fromMap(Map<String, dynamic> map) {
    final rawConnections = map['connections'];
    final connections = <UserConnection>[];
    if (rawConnections is List) {
      for (final item in rawConnections) {
        if (item is Map) {
          connections.add(
            UserConnection.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final rawPlatforms = map['platforms'];
    final platforms = <ConnectionPlatformInfo>[];
    if (rawPlatforms is List) {
      for (final item in rawPlatforms) {
        if (item is Map) {
          platforms.add(
            ConnectionPlatformInfo.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return ConnectionsListResult(
      connections: connections,
      platforms: platforms,
    );
  }

  @override
  List<Object?> get props => [connections, platforms];
}
