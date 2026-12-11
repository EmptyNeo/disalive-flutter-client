import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

enum IceEventStatus {
  active,
  completed,
  expired;

  static IceEventStatus fromString(String? value) {
    switch (value?.toLowerCase().trim()) {
      case 'completed':
        return IceEventStatus.completed;
      case 'expired':
        return IceEventStatus.expired;
      case 'active':
      default:
        return IceEventStatus.active;
    }
  }
}

class IceEventUser extends Equatable {
  const IceEventUser({
    required this.userId,
    required this.username,
    required this.displayName,
    this.pathImage,
    this.clicks = 0,
    this.avatarDecoration,
  });

  final int userId;
  final String username;
  final String displayName;
  final String? pathImage;
  final int clicks;
  final AvatarDecoration? avatarDecoration;

  String get effectiveName =>
      displayName.trim().isNotEmpty ? displayName.trim() : username;

  String? get avatarUrl {
    final p = pathImage?.trim();
    if (p == null || p.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(p);
    return resolved.isEmpty ? null : resolved;
  }

  factory IceEventUser.fromMap(Map<String, dynamic> map) {
    final rawDecoration = map['avatarDecoration'];
    AvatarDecoration? decoration;
    if (rawDecoration is Map) {
      decoration = AvatarDecoration.fromMap(
        Map<String, dynamic>.from(rawDecoration),
      );
    }
    return IceEventUser(
      userId: DataParser.parseInt(map['userId'] ?? map['id']) ?? 0,
      username: (map['username'] ?? '').toString(),
      displayName: (map['displayName'] ?? map['display_name'] ?? '').toString(),
      pathImage: (map['pathImage'] ?? map['path_image'])?.toString(),
      clicks: DataParser.parseInt(map['clicks']) ?? 0,
      avatarDecoration: decoration,
    );
  }

  @override
  List<Object?> get props => [
    userId,
    username,
    displayName,
    pathImage,
    clicks,
    avatarDecoration,
  ];
}

class IceEventRewardDecoration extends Equatable {
  const IceEventRewardDecoration({
    required this.id,
    required this.name,
    this.description,
    this.pathImage,
  });

  final int id;
  final String name;
  final String? description;
  final String? pathImage;

  String? get imageUrl {
    final p = pathImage?.trim();
    if (p == null || p.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(p);
    return resolved.isEmpty ? null : resolved;
  }

  factory IceEventRewardDecoration.fromMap(Map<String, dynamic> map) {
    return IceEventRewardDecoration(
      id: DataParser.parseInt(map['id']) ?? 0,
      name: (map['name'] ?? '').toString(),
      description: map['description']?.toString(),
      pathImage: (map['pathImage'] ?? map['path_image'])?.toString(),
    );
  }

  @override
  List<Object?> get props => [id, name, description, pathImage];
}

class IceEventRewardBadge extends Equatable {
  const IceEventRewardBadge({
    required this.id,
    required this.name,
    this.description,
    this.iconPath,
    this.color,
  });

  final int id;
  final String name;
  final String? description;
  final String? iconPath;
  final String? color;

  String? get imageUrl {
    final p = iconPath?.trim();
    if (p == null || p.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(p);
    return resolved.isEmpty ? null : resolved;
  }

  factory IceEventRewardBadge.fromMap(Map<String, dynamic> map) {
    return IceEventRewardBadge(
      id: DataParser.parseInt(map['id']) ?? 0,
      name: (map['name'] ?? '').toString(),
      description: map['description']?.toString(),
      iconPath: (map['iconPath'] ?? map['icon_path'])?.toString(),
      color: map['color']?.toString(),
    );
  }

  @override
  List<Object?> get props => [id, name, description, iconPath, color];
}

class IceEventRewards extends Equatable {
  const IceEventRewards({
    this.participantDecoration,
    this.uniqueDecoration,
    this.participantBadge,
    this.uniqueBadge,
  });

  final IceEventRewardDecoration? participantDecoration;
  final IceEventRewardDecoration? uniqueDecoration;
  final IceEventRewardBadge? participantBadge;
  final IceEventRewardBadge? uniqueBadge;

  factory IceEventRewards.fromMap(Map<String, dynamic> map) {
    Map<String, dynamic>? asMap(dynamic v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;

    final pDec = asMap(map['participantDecoration']);
    final uDec = asMap(map['uniqueDecoration']);
    final pBadge = asMap(map['participantBadge']);
    final uBadge = asMap(map['uniqueBadge']);

    return IceEventRewards(
      participantDecoration: pDec != null
          ? IceEventRewardDecoration.fromMap(pDec)
          : null,
      uniqueDecoration: uDec != null
          ? IceEventRewardDecoration.fromMap(uDec)
          : null,
      participantBadge: pBadge != null
          ? IceEventRewardBadge.fromMap(pBadge)
          : null,
      uniqueBadge: uBadge != null ? IceEventRewardBadge.fromMap(uBadge) : null,
    );
  }

  @override
  List<Object?> get props => [
    participantDecoration,
    uniqueDecoration,
    participantBadge,
    uniqueBadge,
  ];
}

class IceEventNextTarget extends Equatable {
  const IceEventNextTarget({
    this.isLeader = false,
    this.leadBy = 0,
    this.targetRank,
    this.clicksNeeded = 0,
    this.targetName,
  });

  final bool isLeader;
  final int leadBy;
  final int? targetRank;
  final int clicksNeeded;
  final String? targetName;

  factory IceEventNextTarget.fromMap(Map<String, dynamic> map) {
    return IceEventNextTarget(
      isLeader: DataParser.parseBool(map['isLeader']) ?? false,
      leadBy: DataParser.parseInt(map['leadBy']) ?? 0,
      targetRank: DataParser.parseInt(map['targetRank']),
      clicksNeeded: DataParser.parseInt(map['clicksNeeded']) ?? 0,
      targetName: map['targetName']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
    isLeader,
    leadBy,
    targetRank,
    clicksNeeded,
    targetName,
  ];
}

class IceEventMe extends Equatable {
  const IceEventMe({
    required this.userId,
    required this.clicks,
    this.rank,
    required this.username,
    required this.displayName,
    this.pathImage,
    this.nextTarget,
  });

  final int userId;
  final int clicks;
  final int? rank;
  final String username;
  final String displayName;
  final String? pathImage;
  final IceEventNextTarget? nextTarget;

  String get effectiveName =>
      displayName.trim().isNotEmpty ? displayName.trim() : username;

  String? get avatarUrl {
    final p = pathImage?.trim();
    if (p == null || p.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(p);
    return resolved.isEmpty ? null : resolved;
  }

  IceEventMe copyWith({
    int? clicks,
    int? rank,
    IceEventNextTarget? nextTarget,
  }) {
    return IceEventMe(
      userId: userId,
      clicks: clicks ?? this.clicks,
      rank: rank ?? this.rank,
      username: username,
      displayName: displayName,
      pathImage: pathImage,
      nextTarget: nextTarget ?? this.nextTarget,
    );
  }

  factory IceEventMe.fromMap(Map<String, dynamic> map) {
    final rawNext = map['nextTarget'];
    return IceEventMe(
      userId: DataParser.parseInt(map['userId'] ?? map['id']) ?? 0,
      clicks: DataParser.parseInt(map['clicks']) ?? 0,
      rank: DataParser.parseInt(map['rank']),
      username: (map['username'] ?? '').toString(),
      displayName: (map['displayName'] ?? map['display_name'] ?? '').toString(),
      pathImage: (map['pathImage'] ?? map['path_image'])?.toString(),
      nextTarget: rawNext is Map
          ? IceEventNextTarget.fromMap(Map<String, dynamic>.from(rawNext))
          : null,
    );
  }

  @override
  List<Object?> get props => [
    userId,
    clicks,
    rank,
    username,
    displayName,
    pathImage,
    nextTarget,
  ];
}

class IceEventInfo extends Equatable {
  const IceEventInfo({
    required this.id,
    required this.title,
    required this.status,
    required this.targetClicks,
    required this.totalClicks,
    required this.progressPercent,
    required this.cooldownMs,
    required this.durationDays,
    this.startedAt,
    this.endsAt,
    this.completedAt,
    this.rewardsDistributed = false,
    this.isVisible = true,
    this.winnerUserId,
    this.totalParticipants = 0,
    this.activeNow = 0,
    this.winner,
    this.lastHitter,
    this.rewards = const IceEventRewards(),
    this.me,
  });

  final int id;
  final String title;
  final IceEventStatus status;
  final int targetClicks;
  final int totalClicks;
  final double progressPercent;
  final int cooldownMs;
  final int durationDays;
  final DateTime? startedAt;
  final DateTime? endsAt;
  final DateTime? completedAt;
  final bool rewardsDistributed;
  final bool isVisible;
  final int? winnerUserId;
  final int totalParticipants;
  final int activeNow;
  final IceEventUser? winner;
  final IceEventUser? lastHitter;
  final IceEventRewards rewards;
  final IceEventMe? me;

  bool get isActive => status == IceEventStatus.active;
  bool get isCompleted => status == IceEventStatus.completed;
  bool get isExpired => status == IceEventStatus.expired;

  int get remainingClicks =>
      targetClicks > totalClicks ? targetClicks - totalClicks : 0;

  double get computedProgress => targetClicks <= 0
      ? 0.0
      : (totalClicks / targetClicks).clamp(0.0, 1.0);

  double get computedPercent => targetClicks <= 0
      ? progressPercent.clamp(0.0, 100.0)
      : ((totalClicks / targetClicks) * 100.0).clamp(0.0, 100.0);

  bool get isCurrentUserWinner {
    final myId = me?.userId;
    if (myId == null || myId <= 0) return false;
    final winId = winner?.userId ?? winnerUserId;
    return winId != null && winId == myId;
  }

  IceEventInfo copyWith({
    IceEventStatus? status,
    int? targetClicks,
    int? totalClicks,
    double? progressPercent,
    int? cooldownMs,
    int? totalParticipants,
    int? activeNow,
    IceEventUser? winner,
    IceEventUser? lastHitter,
    IceEventMe? me,
  }) {
    final nextTotal = totalClicks ?? this.totalClicks;
    final nextTarget = targetClicks ?? this.targetClicks;
    final nextPercent =
        progressPercent ??
        (nextTarget > 0
            ? ((nextTotal / nextTarget) * 100.0).clamp(0.0, 100.0)
            : this.progressPercent);
    return IceEventInfo(
      id: id,
      title: title,
      status: status ?? this.status,
      targetClicks: nextTarget,
      totalClicks: nextTotal,
      progressPercent: nextPercent,
      cooldownMs: cooldownMs ?? this.cooldownMs,
      durationDays: durationDays,
      startedAt: startedAt,
      endsAt: endsAt,
      completedAt: completedAt,
      rewardsDistributed: rewardsDistributed,
      isVisible: isVisible,
      winnerUserId: winner?.userId ?? winnerUserId,
      totalParticipants: totalParticipants ?? this.totalParticipants,
      activeNow: activeNow ?? this.activeNow,
      winner: winner ?? this.winner,
      lastHitter: lastHitter ?? this.lastHitter,
      rewards: rewards,
      me: me ?? this.me,
    );
  }

  static DateTime? _parseDate(dynamic v) {
    if (v == null) return null;
    final raw = v.toString().trim();
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }

  factory IceEventInfo.fromMap(Map<String, dynamic> map) {
    final targetClicks = DataParser.parseInt(map['targetClicks']) ?? 1000000;
    final totalClicks = DataParser.parseInt(map['totalClicks']) ?? 0;
    final rawPercent = map['progressPercent'];
    final parsedPercent = rawPercent is num
        ? rawPercent.toDouble()
        : double.tryParse(rawPercent?.toString() ?? '') ??
              (targetClicks > 0 ? (totalClicks / targetClicks) * 100.0 : 0.0);

    final rawWinner = map['winner'];
    final rawLastHitter = map['lastHitter'];
    final rawRewards = map['rewards'];
    final rawMe = map['me'];

    return IceEventInfo(
      id: DataParser.parseInt(map['id']) ?? 0,
      title: (map['title'] ?? 'Ледяной куб').toString(),
      status: IceEventStatus.fromString(map['status']?.toString()),
      targetClicks: targetClicks > 0 ? targetClicks : 1000000,
      totalClicks: totalClicks,
      progressPercent: parsedPercent.clamp(0.0, 100.0),
      cooldownMs: DataParser.parseInt(map['cooldownMs']) ?? 500,
      durationDays: DataParser.parseInt(map['durationDays']) ?? 14,
      startedAt: _parseDate(map['startedAt']),
      endsAt: _parseDate(map['endsAt']),
      completedAt: _parseDate(map['completedAt']),
      rewardsDistributed:
          DataParser.parseBool(map['rewardsDistributed']) ?? false,
      isVisible: DataParser.parseBool(map['isVisible']) ?? true,
      winnerUserId: DataParser.parseInt(map['winnerUserId']),
      totalParticipants: DataParser.parseInt(map['totalParticipants']) ?? 0,
      activeNow: DataParser.parseInt(map['activeNow']) ?? 0,
      winner: rawWinner is Map
          ? IceEventUser.fromMap(Map<String, dynamic>.from(rawWinner))
          : null,
      lastHitter: rawLastHitter is Map
          ? IceEventUser.fromMap(Map<String, dynamic>.from(rawLastHitter))
          : null,
      rewards: rawRewards is Map
          ? IceEventRewards.fromMap(Map<String, dynamic>.from(rawRewards))
          : const IceEventRewards(),
      me: rawMe is Map
          ? IceEventMe.fromMap(Map<String, dynamic>.from(rawMe))
          : null,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    status,
    targetClicks,
    totalClicks,
    progressPercent,
    cooldownMs,
    durationDays,
    startedAt,
    endsAt,
    completedAt,
    rewardsDistributed,
    isVisible,
    winnerUserId,
    totalParticipants,
    activeNow,
    winner,
    lastHitter,
    rewards,
    me,
  ];
}

class IceEventStateResponse extends Equatable {
  const IceEventStateResponse({
    required this.available,
    required this.isAdmin,
    this.serverTime,
    this.event,
  });

  final bool available;
  final bool isAdmin;
  final DateTime? serverTime;
  final IceEventInfo? event;

  factory IceEventStateResponse.fromMap(Map<String, dynamic> map) {
    final rawEvent = map['event'];
    final rawServerTime = map['serverTime']?.toString();
    return IceEventStateResponse(
      available: DataParser.parseBool(map['available']) ?? false,
      isAdmin: DataParser.parseBool(map['isAdmin']) ?? false,
      serverTime: rawServerTime != null
          ? DateTime.tryParse(rawServerTime)?.toUtc()
          : null,
      event: rawEvent is Map
          ? IceEventInfo.fromMap(Map<String, dynamic>.from(rawEvent))
          : null,
    );
  }

  @override
  List<Object?> get props => [available, isAdmin, serverTime, event];
}

class IceEventClickResult extends Equatable {
  const IceEventClickResult({
    required this.ok,
    required this.eventId,
    required this.totalClicks,
    required this.targetClicks,
    required this.userClicks,
    required this.cooldownMs,
    required this.completed,
    this.winner,
    this.user,
  });

  final bool ok;
  final int eventId;
  final int totalClicks;
  final int targetClicks;
  final int userClicks;
  final int cooldownMs;
  final bool completed;
  final IceEventUser? winner;
  final IceEventUser? user;

  factory IceEventClickResult.fromMap(Map<String, dynamic> map) {
    final rawWinner = map['winner'];
    final rawUser = map['user'];
    return IceEventClickResult(
      ok: DataParser.parseBool(map['ok']) ?? true,
      eventId: DataParser.parseInt(map['eventId']) ?? 0,
      totalClicks: DataParser.parseInt(map['totalClicks']) ?? 0,
      targetClicks: DataParser.parseInt(map['targetClicks']) ?? 1000000,
      userClicks: DataParser.parseInt(map['userClicks']) ?? 0,
      cooldownMs: DataParser.parseInt(map['cooldownMs']) ?? 500,
      completed: DataParser.parseBool(map['completed']) ?? false,
      winner: rawWinner is Map
          ? IceEventUser.fromMap(Map<String, dynamic>.from(rawWinner))
          : null,
      user: rawUser is Map
          ? IceEventUser.fromMap(Map<String, dynamic>.from(rawUser))
          : null,
    );
  }

  @override
  List<Object?> get props => [
    ok,
    eventId,
    totalClicks,
    targetClicks,
    userClicks,
    cooldownMs,
    completed,
    winner,
    user,
  ];
}

class IceEventLeaderboardItem extends Equatable {
  const IceEventLeaderboardItem({
    required this.rank,
    required this.userId,
    required this.username,
    required this.displayName,
    this.pathImage,
    this.avatarDecoration,
    required this.clicks,
    required this.isCurrentUser,
  });

  final int rank;
  final int userId;
  final String username;
  final String displayName;
  final String? pathImage;
  final AvatarDecoration? avatarDecoration;
  final int clicks;
  final bool isCurrentUser;

  String get effectiveName =>
      displayName.trim().isNotEmpty ? displayName.trim() : username;

  String? get avatarUrl {
    final p = pathImage?.trim();
    if (p == null || p.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(p);
    return resolved.isEmpty ? null : resolved;
  }

  factory IceEventLeaderboardItem.fromMap(Map<String, dynamic> map) {
    final rawDec = map['avatarDecoration'];
    AvatarDecoration? decoration;
    if (rawDec is Map) {
      decoration = AvatarDecoration.fromMap(Map<String, dynamic>.from(rawDec));
    }
    return IceEventLeaderboardItem(
      rank: DataParser.parseInt(map['rank']) ?? 0,
      userId: DataParser.parseInt(map['userId'] ?? map['id']) ?? 0,
      username: (map['username'] ?? '').toString(),
      displayName: (map['displayName'] ?? map['display_name'] ?? '').toString(),
      pathImage: (map['pathImage'] ?? map['path_image'])?.toString(),
      avatarDecoration: decoration,
      clicks: DataParser.parseInt(map['clicks']) ?? 0,
      isCurrentUser: DataParser.parseBool(map['isCurrentUser']) ?? false,
    );
  }

  @override
  List<Object?> get props => [
    rank,
    userId,
    username,
    displayName,
    pathImage,
    avatarDecoration,
    clicks,
    isCurrentUser,
  ];
}

class IceEventLeaderboardPage extends Equatable {
  const IceEventLeaderboardPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.totalParticipants,
    required this.hasMore,
    this.me,
  });

  final List<IceEventLeaderboardItem> items;
  final int page;
  final int limit;
  final int totalParticipants;
  final bool hasMore;
  final IceEventMe? me;

  factory IceEventLeaderboardPage.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (e) =>
                    IceEventLeaderboardItem.fromMap(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <IceEventLeaderboardItem>[];
    final rawMe = map['me'];
    return IceEventLeaderboardPage(
      items: items,
      page: DataParser.parseInt(map['page']) ?? 1,
      limit: DataParser.parseInt(map['limit']) ?? 25,
      totalParticipants: DataParser.parseInt(map['totalParticipants']) ?? 0,
      hasMore: DataParser.parseBool(map['hasMore']) ?? false,
      me: rawMe is Map
          ? IceEventMe.fromMap(Map<String, dynamic>.from(rawMe))
          : null,
    );
  }

  @override
  List<Object?> get props => [
    items,
    page,
    limit,
    totalParticipants,
    hasMore,
    me,
  ];
}
