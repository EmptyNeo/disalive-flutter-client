import 'package:disalive/data/network/domain.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class BotInstallTargetServer extends Equatable {
  final int id;
  final String name;
  final String? pathAvatar;
  final bool installed;

  const BotInstallTargetServer({
    required this.id,
    required this.name,
    this.pathAvatar,
    this.installed = false,
  });

  factory BotInstallTargetServer.fromMap(Map<String, dynamic> map) {
    return BotInstallTargetServer(
      id: DataParser.parseInt(map['id']) ?? 0,
      name: (map['name'] ?? '').toString(),
      pathAvatar: map['pathAvatar']?.toString(),
      installed: DataParser.parseBool(map['installed']) ?? false,
    );
  }

  String? get avatarUrl {
    final path = pathAvatar?.trim();
    if (path == null || path.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(path);
    return resolved.isEmpty ? null : resolved;
  }

  BotInstallTargetServer copyWith({bool? installed}) => BotInstallTargetServer(
    id: id,
    name: name,
    pathAvatar: pathAvatar,
    installed: installed ?? this.installed,
  );

  @override
  List<Object?> get props => [id, name, pathAvatar, installed];
}

class BotInstallTargets extends Equatable {
  final int botId;
  final List<BotInstallTargetServer> servers;

  const BotInstallTargets({required this.botId, required this.servers});

  factory BotInstallTargets.fromMap(Map<String, dynamic> map) {
    final rawServers = map['servers'];
    final servers = rawServers is List
        ? rawServers
              .whereType<Map>()
              .map(
                (item) => BotInstallTargetServer.fromMap(
                  Map<String, dynamic>.from(item),
                ),
              )
              .where((server) => server.id > 0)
              .toList()
        : const <BotInstallTargetServer>[];
    return BotInstallTargets(
      botId: DataParser.parseInt(map['botId']) ?? 0,
      servers: servers,
    );
  }

  @override
  List<Object?> get props => [botId, servers];
}
