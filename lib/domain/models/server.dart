// lib/domain/models/server.dart
import 'package:disalive/domain/enums/server_type.dart';
import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/domain/models/server_tag.dart';
import 'package:equatable/equatable.dart';
import 'package:disalive/domain/models/entity_ban.dart';

class Server extends Equatable {
  final EntityBan? ban;
  final bool hasBanInfo;
  final int? id;
  final int? fkOwner;
  final String? name;
  final String? vanityCode;
  final String? description;
  final String? pathAvatar;
  final String? pathBanner;
  final String? pathBannerKey;
  final int? canInvite;
  final int? private;
  final bool isAdult;
  final ServerType? category;
  final int? fkMainChannel;
  final int? fkMainRole;
  final RoleMember? mainRole;
  final bool? isBlocked;
  final int? memberCount;
  final int? memberId;
  final int? onlineMemberCount;
  final int? newMessagesCount;
  final List<int>? channelChatIds;
  final int? mainChatId;
  final int? roleId;
  final bool? isOwner;
  final bool? muted;
  final Map<String, bool>? permissions;
  final List<ServerTag> tags;

  const Server({
    this.ban,
    this.hasBanInfo = false,
    this.id,
    this.fkOwner,
    this.name,
    this.vanityCode,
    this.description,
    this.pathAvatar,
    this.pathBanner,
    this.pathBannerKey,
    this.canInvite,
    this.private,
    this.isAdult = false,
    this.category,
    this.fkMainChannel,
    this.fkMainRole,
    this.mainRole,
    this.isBlocked,
    this.memberCount,
    this.memberId,
    this.onlineMemberCount,
    this.newMessagesCount,
    this.channelChatIds,
    this.mainChatId,
    this.roleId,
    this.isOwner,
    this.muted,
    this.permissions,
    this.tags = const [],
  });

  factory Server.fromMap(Map<String, dynamic> map) {
    Map<String, bool>? permissions;
    final rawPermissions = map['permissions'];
    if (rawPermissions is Map) {
      permissions = rawPermissions.map(
        (key, value) => MapEntry(
          key.toString(),
          value == true || value == 1 || value == '1',
        ),
      );
    } else if (rawPermissions is List && rawPermissions.isEmpty) {
      // PHP сериализует пустой массив прав как [], а не как {}.
      permissions = const {};
    }

    List<int>? channelChatIds;
    if (map['channelChatIds'] != null && map['channelChatIds'] is List) {
      channelChatIds = (map['channelChatIds'] as List)
          .map((e) => e as int)
          .toList();
    }

    return Server(
      ban: map['ban'] is Map ? EntityBan.fromMap(map['ban'] as Map) : null,
      hasBanInfo: map.containsKey('ban'),
      id: map['id'],
      fkOwner: map['fkOwner'],
      name: map['name'],
      vanityCode:
          (map['vanityCode'] as String?)?.trim().isNotEmpty == true
          ? (map['vanityCode'] as String).trim()
          : null,
      description: map['description'] as String?,
      pathAvatar: map['pathAvatar'],
      pathBanner: map['pathBanner'],
      pathBannerKey: map['pathBannerKey'],
      canInvite: map['canInvite'],
      private: map['private'],
      isAdult:
          map['isAdult'] == true ||
          map['isAdult'] == 1 ||
          map['isAdult'] == '1',
      category: map['category'] == null
          ? null
          : ServerType.fromString(map['category'] as String?),
      fkMainChannel: map['fkMainChannel'],
      fkMainRole: map['fkMainRole'] is int
          ? map['fkMainRole'] as int
          : int.tryParse(map['fkMainRole']?.toString() ?? ''),
      mainRole: map['mainRole'] is Map
          ? RoleMember.fromMap(
              Map<String, dynamic>.from(map['mainRole'] as Map),
            )
          : null,
      isBlocked: map['isBlocked'],
      memberCount: map['memberCount'],
      memberId: map['memberId'] is int
          ? map['memberId'] as int
          : int.tryParse(map['memberId']?.toString() ?? ''),
      onlineMemberCount: map['onlineMemberCount'],
      newMessagesCount: map['newMessagesCount'],
      channelChatIds: channelChatIds,
      mainChatId: map['mainChatId'],
      roleId: map['roleId'],
      isOwner: map['isOwner'],
      muted: map['muted'],
      permissions: permissions,
      tags: (map['tags'] as List? ?? const [])
          .whereType<Map>()
          .map((tag) => ServerTag.fromMap(Map<String, dynamic>.from(tag)))
          .toList(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (hasBanInfo || ban != null) 'ban': ban?.toMap(),
      if (id != null) 'id': id,
      if (fkOwner != null) 'fkOwner': fkOwner,
      if (name != null) 'name': name,
      'vanityCode': vanityCode,
      'description': description,
      if (pathAvatar != null) 'pathAvatar': pathAvatar,
      'pathBanner': pathBanner,
      'pathBannerKey': pathBannerKey,
      if (canInvite != null) 'canInvite': canInvite,
      if (private != null) 'private': private,
      'isAdult': isAdult,
      if (category != null) 'category': category!.value,
      if (fkMainChannel != null) 'fkMainChannel': fkMainChannel,
      'fkMainRole': fkMainRole,
      'mainRole': mainRole?.toMap(),
      if (isBlocked != null) 'isBlocked': isBlocked,
      if (memberCount != null) 'memberCount': memberCount,
      if (memberId != null) 'memberId': memberId,
      if (onlineMemberCount != null) 'onlineMemberCount': onlineMemberCount,
      if (newMessagesCount != null) 'newMessagesCount': newMessagesCount,
      if (channelChatIds != null) 'channelChatIds': channelChatIds,
      if (mainChatId != null) 'mainChatId': mainChatId,
      if (roleId != null) 'roleId': roleId,
      if (isOwner != null) 'isOwner': isOwner,
      if (muted != null) 'muted': muted,
      if (permissions != null) 'permissions': permissions,
      'tags': tags.map((tag) => tag.toMap()).toList(),
    };
  }

  Server copyWith({
    EntityBan? ban,
    bool clearBan = false,
    bool? hasBanInfo,
    int? id,
    int? fkOwner,
    String? name,
    String? vanityCode,
    bool clearVanityCode = false,
    String? description,
    bool clearDescription = false,
    String? pathAvatar,
    String? pathBanner,
    String? pathBannerKey,
    int? canInvite,
    int? private,
    bool? isAdult,
    ServerType? category,
    int? fkMainChannel,
    int? fkMainRole,
    RoleMember? mainRole,
    bool? isBlocked,
    int? memberCount,
    int? memberId,
    int? onlineMemberCount,
    int? newMessagesCount,
    List<int>? channelChatIds,
    int? mainChatId,
    int? roleId,
    bool? isOwner,
    bool? muted,
    Map<String, bool>? permissions,
    List<ServerTag>? tags,
  }) {
    return Server(
      ban: clearBan ? null : ban ?? this.ban,
      hasBanInfo: hasBanInfo ?? (clearBan || ban != null || this.hasBanInfo),
      id: id ?? this.id,
      fkOwner: fkOwner ?? this.fkOwner,
      name: name ?? this.name,
      vanityCode: clearVanityCode ? null : (vanityCode ?? this.vanityCode),
      description: clearDescription ? null : (description ?? this.description),
      pathAvatar: pathAvatar ?? this.pathAvatar,
      pathBanner: pathBanner ?? this.pathBanner,
      pathBannerKey: pathBannerKey ?? this.pathBannerKey,
      canInvite: canInvite ?? this.canInvite,
      private: private ?? this.private,
      isAdult: isAdult ?? this.isAdult,
      category: category ?? this.category,
      fkMainChannel: fkMainChannel ?? this.fkMainChannel,
      fkMainRole: fkMainRole ?? this.fkMainRole,
      mainRole: mainRole ?? this.mainRole,
      isBlocked: isBlocked ?? this.isBlocked,
      memberCount: memberCount ?? this.memberCount,
      memberId: memberId ?? this.memberId,
      onlineMemberCount: onlineMemberCount ?? this.onlineMemberCount,
      newMessagesCount: newMessagesCount ?? this.newMessagesCount,
      channelChatIds: channelChatIds ?? this.channelChatIds,
      mainChatId: mainChatId ?? this.mainChatId,
      roleId: roleId ?? this.roleId,
      isOwner: isOwner ?? this.isOwner,
      muted: muted ?? this.muted,
      permissions: permissions ?? this.permissions,
      tags: tags ?? this.tags,
    );
  }

  // Вспомогательные геттеры
  bool get isServerOwner => isOwner ?? false;
  bool get isServerMuted => muted ?? false;
  bool get canInviteUsers => canInvite == 1;
  bool get isPrivate => private == 1;
  bool canAccess({required bool userIsAdult}) => !isAdult || userIsAdult;
  bool get isServerBlocked => isBlocked ?? false;
  bool get hasPermissions => permissions != null && permissions!.isNotEmpty;

  bool hasPermission(String permission) {
    return permissions?[permission] ?? false;
  }

  @override
  List<Object?> get props => [
    ban,
    hasBanInfo,
    id,
    fkOwner,
    name,
    vanityCode,
    description,
    pathAvatar,
    pathBanner,
    pathBannerKey,
    canInvite,
    private,
    isAdult,
    category,
    fkMainChannel,
    fkMainRole,
    mainRole,
    isBlocked,
    memberCount,
    memberId,
    onlineMemberCount,
    newMessagesCount,
    channelChatIds,
    mainChatId,
    roleId,
    isOwner,
    muted,
    permissions,
    tags,
  ];
}
