import 'package:disalive/domain/models/permissions.dart';
import 'package:disalive/domain/models/server.dart';

class ServerActionPermissions {
  final bool canInvite;
  final bool canManageServer;
  final bool canManageChannels;
  final bool canManageCategories;
  final bool canManageRoles;
  final bool canManageMembers;
  final bool canManageInvites;
  final bool canManageEvents;

  bool get canOpenSettings =>
      canManageServer || canManageRoles || canManageMembers || canManageInvites;

  const ServerActionPermissions._({
    required this.canInvite,
    required this.canManageServer,
    required this.canManageChannels,
    required this.canManageCategories,
    required this.canManageRoles,
    required this.canManageMembers,
    required this.canManageInvites,
    required this.canManageEvents,
  });

  factory ServerActionPermissions.fromServer(Server server) {
    final isOwner = server.isServerOwner;
    final canManageServer =
        isOwner || server.hasPermission(ServerPermissions.manageServer);
    return ServerActionPermissions._(
      canInvite:
          isOwner || server.hasPermission(ServerPermissions.manageInvites),
      canManageServer: canManageServer,
      canManageChannels:
          isOwner || server.hasPermission(ServerPermissions.manageChannels),
      canManageCategories:
          isOwner || server.hasPermission(ServerPermissions.manageCategories),
      canManageRoles:
          isOwner || server.hasPermission(ServerPermissions.manageRoles),
      canManageMembers:
          isOwner || server.hasPermission(ServerPermissions.manageMembers),
      canManageInvites:
          isOwner || server.hasPermission(ServerPermissions.manageInvites),
      canManageEvents:
          canManageServer ||
          server.hasPermission(ServerPermissions.manageEvents),
    );
  }
}
