import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/enums/guild_tag_badge.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class GuildTag extends Equatable {
  const GuildTag({
    required this.serverId,
    this.serverName,
    this.pathAvatar,
    required this.tag,
    required this.badge,
    required this.color,
  });

  final int serverId;
  final String? serverName;
  final String? pathAvatar;
  final String tag;
  final String badge;
  final String color;

  GuildTagBadge get badgeEnum => GuildTagBadge.fromString(badge);

  String? get avatarUrl {
    final raw = pathAvatar?.trim();
    if (raw == null || raw.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(raw);
    return resolved.isEmpty ? null : resolved;
  }

  static String? _nullableStr(dynamic value) {
    if (value == null) return null;
    final str = value.toString().trim();
    return str.isEmpty ? null : str;
  }

  factory GuildTag.fromMap(Map<String, dynamic> map) {
    final rawColor = _nullableStr(map['color']) ?? '#0e6ee2';
    final rawBadge = _nullableStr(map['badge']) ?? GuildTagBadge.shield.value;
    return GuildTag(
      serverId: DataParser.parseInt(map['serverId'] ?? map['server_id']) ?? 0,
      serverName: _nullableStr(map['serverName'] ?? map['server_name']),
      pathAvatar: _nullableStr(map['pathAvatar'] ?? map['path_avatar']),
      tag: (map['tag'] ?? '').toString().trim(),
      badge: rawBadge.toLowerCase(),
      color: rawColor,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'serverId': serverId,
      if (serverName != null) 'serverName': serverName,
      if (pathAvatar != null) 'pathAvatar': pathAvatar,
      'tag': tag,
      'badge': badge,
      'color': color,
    };
  }

  GuildTag copyWith({
    int? serverId,
    String? serverName,
    String? pathAvatar,
    String? tag,
    String? badge,
    String? color,
  }) {
    return GuildTag(
      serverId: serverId ?? this.serverId,
      serverName: serverName ?? this.serverName,
      pathAvatar: pathAvatar ?? this.pathAvatar,
      tag: tag ?? this.tag,
      badge: badge ?? this.badge,
      color: color ?? this.color,
    );
  }

  @override
  List<Object?> get props => [
    serverId,
    serverName,
    pathAvatar,
    tag,
    badge,
    color,
  ];
}

class GuildTagServerCard extends Equatable {
  const GuildTagServerCard({
    required this.id,
    required this.name,
    this.description,
    this.pathAvatar,
    this.pathBanner,
    this.tags = const [],
    this.isPrivate = false,
    this.memberCount = 0,
    this.onlineMemberCount = 0,
    this.isMember = false,
    this.isEquipped = false,
    this.serverTag,
  });

  final int id;
  final String name;
  final String? description;
  final String? pathAvatar;
  final String? pathBanner;
  final List<String> tags;
  final bool isPrivate;
  final int memberCount;
  final int onlineMemberCount;
  final bool isMember;
  final bool isEquipped;
  final GuildTag? serverTag;

  String? get avatarUrl {
    final raw = pathAvatar?.trim();
    if (raw == null || raw.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(raw);
    return resolved.isEmpty ? null : resolved;
  }

  String? get bannerUrl {
    final raw = pathBanner?.trim();
    if (raw == null || raw.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(raw);
    return resolved.isEmpty ? null : resolved;
  }

  static bool _parseBool(dynamic value, {bool fallback = false}) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final norm = value.trim().toLowerCase();
      if (norm == '1' || norm == 'true' || norm == 'yes') return true;
      if (norm == '0' || norm == 'false' || norm == 'no') return false;
    }
    return DataParser.parseBool(value) ?? fallback;
  }

  factory GuildTagServerCard.fromMap(Map<String, dynamic> map) {
    final rawTags = map['tags'];
    final tags = <String>[];
    if (rawTags is List) {
      for (final item in rawTags) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty) tags.add(s);
      }
    }

    final rawTag = map['serverTag'];
    final parsedServerTag = rawTag is Map
        ? GuildTag.fromMap(Map<String, dynamic>.from(rawTag))
        : null;

    final rawDesc = map['description']?.toString();
    final rawAvatar = (map['pathAvatar'] ?? map['path_avatar'])?.toString().trim();
    final rawBanner = (map['pathBanner'] ?? map['path_banner'])?.toString().trim();

    return GuildTagServerCard(
      id: DataParser.parseInt(map['id']) ?? parsedServerTag?.serverId ?? 0,
      name: (map['name'] ?? parsedServerTag?.serverName ?? 'Сервер').toString(),
      description: rawDesc != null && rawDesc.trim().isNotEmpty ? rawDesc : null,
      pathAvatar: rawAvatar != null && rawAvatar.isNotEmpty ? rawAvatar : null,
      pathBanner: rawBanner != null && rawBanner.isNotEmpty ? rawBanner : null,
      tags: tags,
      isPrivate: _parseBool(map['isPrivate'] ?? map['private']),
      memberCount:
          DataParser.parseInt(map['memberCount'] ?? map['member_count']) ?? 0,
      onlineMemberCount:
          DataParser.parseInt(
            map['onlineMemberCount'] ?? map['online_member_count'],
          ) ??
          0,
      isMember: _parseBool(map['isMember']),
      isEquipped: _parseBool(map['isEquipped']),
      serverTag: parsedServerTag,
    );
  }

  GuildTagServerCard copyWith({
    int? id,
    String? name,
    String? description,
    String? pathAvatar,
    String? pathBanner,
    List<String>? tags,
    bool? isPrivate,
    int? memberCount,
    int? onlineMemberCount,
    bool? isMember,
    bool? isEquipped,
    GuildTag? serverTag,
  }) {
    return GuildTagServerCard(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      pathAvatar: pathAvatar ?? this.pathAvatar,
      pathBanner: pathBanner ?? this.pathBanner,
      tags: tags ?? this.tags,
      isPrivate: isPrivate ?? this.isPrivate,
      memberCount: memberCount ?? this.memberCount,
      onlineMemberCount: onlineMemberCount ?? this.onlineMemberCount,
      isMember: isMember ?? this.isMember,
      isEquipped: isEquipped ?? this.isEquipped,
      serverTag: serverTag ?? this.serverTag,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    pathAvatar,
    pathBanner,
    tags,
    isPrivate,
    memberCount,
    onlineMemberCount,
    isMember,
    isEquipped,
    serverTag,
  ];
}

class ServerGuildTagResponse extends Equatable {
  const ServerGuildTagResponse({
    this.serverTag,
    this.badges = const [],
  });

  final GuildTag? serverTag;
  final List<String> badges;

  factory ServerGuildTagResponse.fromMap(Map<String, dynamic> map) {
    final rawTag = map['serverTag'];
    final rawBadges = map['badges'];
    final badges = <String>[];
    if (rawBadges is List) {
      for (final item in rawBadges) {
        final s = item?.toString().trim().toLowerCase() ?? '';
        if (s.isNotEmpty) badges.add(s);
      }
    }
    return ServerGuildTagResponse(
      serverTag: rawTag is Map
          ? GuildTag.fromMap(Map<String, dynamic>.from(rawTag))
          : null,
      badges: badges,
    );
  }

  @override
  List<Object?> get props => [serverTag, badges];
}

class UserGuildTagsResult extends Equatable {
  const UserGuildTagsResult({
    this.activeTag,
    this.activeServerId,
    this.availableTags = const [],
  });

  final GuildTag? activeTag;
  final int? activeServerId;
  final List<GuildTag> availableTags;

  factory UserGuildTagsResult.fromMap(Map<String, dynamic> map) {
    final rawActive = map['activeTag'];
    final activeTag = rawActive is Map
        ? GuildTag.fromMap(Map<String, dynamic>.from(rawActive))
        : null;
    final parsedServerId = DataParser.parseInt(map['activeServerId']);
    final activeServerId =
        (parsedServerId != null && parsedServerId > 0)
        ? parsedServerId
        : activeTag?.serverId;

    final rawAvailable = map['availableTags'];
    final available = <GuildTag>[];
    if (rawAvailable is List) {
      for (final item in rawAvailable) {
        if (item is Map) {
          available.add(GuildTag.fromMap(Map<String, dynamic>.from(item)));
        }
      }
    }

    return UserGuildTagsResult(
      activeTag: activeTag,
      activeServerId: activeServerId,
      availableTags: available,
    );
  }

  UserGuildTagsResult copyWith({
    GuildTag? activeTag,
    bool clearActiveTag = false,
    int? activeServerId,
    bool clearActiveServerId = false,
    List<GuildTag>? availableTags,
  }) {
    return UserGuildTagsResult(
      activeTag: clearActiveTag ? null : (activeTag ?? this.activeTag),
      activeServerId: clearActiveServerId
          ? null
          : (activeServerId ?? this.activeServerId),
      availableTags: availableTags ?? this.availableTags,
    );
  }

  @override
  List<Object?> get props => [activeTag, activeServerId, availableTags];
}
