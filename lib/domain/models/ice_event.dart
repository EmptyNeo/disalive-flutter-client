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
    this.silverDecoration,
    this.bronzeDecoration,
    this.participantBadge,
    this.uniqueBadge,
    this.silverBadge,
    this.bronzeBadge,
  });

  final IceEventRewardDecoration? participantDecoration;
  final IceEventRewardDecoration? uniqueDecoration;
  final IceEventRewardDecoration? silverDecoration;
  final IceEventRewardDecoration? bronzeDecoration;
  final IceEventRewardBadge? participantBadge;
  final IceEventRewardBadge? uniqueBadge;
  final IceEventRewardBadge? silverBadge;
  final IceEventRewardBadge? bronzeBadge;

  factory IceEventRewards.fromMap(Map<String, dynamic> map) {
    Map<String, dynamic>? asMap(dynamic v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;

    final pDec = asMap(map['participantDecoration']);
    final uDec = asMap(map['uniqueDecoration']);
    final sDec = asMap(map['silverDecoration']);
    final bDec = asMap(map['bronzeDecoration']);
    final pBadge = asMap(map['participantBadge']);
    final uBadge = asMap(map['uniqueBadge']);
    final sBadge = asMap(map['silverBadge']);
    final bBadge = asMap(map['bronzeBadge']);

    return IceEventRewards(
      participantDecoration: pDec != null
          ? IceEventRewardDecoration.fromMap(pDec)
          : null,
      uniqueDecoration: uDec != null
          ? IceEventRewardDecoration.fromMap(uDec)
          : null,
      silverDecoration: sDec != null
          ? IceEventRewardDecoration.fromMap(sDec)
          : null,
      bronzeDecoration: bDec != null
          ? IceEventRewardDecoration.fromMap(bDec)
          : null,
      participantBadge: pBadge != null
          ? IceEventRewardBadge.fromMap(pBadge)
          : null,
      uniqueBadge: uBadge != null ? IceEventRewardBadge.fromMap(uBadge) : null,
      silverBadge: sBadge != null ? IceEventRewardBadge.fromMap(sBadge) : null,
      bronzeBadge: bBadge != null ? IceEventRewardBadge.fromMap(bBadge) : null,
    );
  }

  @override
  List<Object?> get props => [
    participantDecoration,
    uniqueDecoration,
    silverDecoration,
    bronzeDecoration,
    participantBadge,
    uniqueBadge,
    silverBadge,
    bronzeBadge,
  ];
}

class IceEventPodium extends Equatable {
  const IceEventPodium({
    this.first,
    this.second,
    this.third,
  });

  final IceEventUser? first;
  final IceEventUser? second;
  final IceEventUser? third;

  bool get isEmpty => first == null && second == null && third == null;

  factory IceEventPodium.fromMap(Map<String, dynamic> map) {
    IceEventUser? parseSlot(dynamic raw) =>
        raw is Map ? IceEventUser.fromMap(Map<String, dynamic>.from(raw)) : null;

    return IceEventPodium(
      first: parseSlot(map['first']),
      second: parseSlot(map['second']),
      third: parseSlot(map['third']),
    );
  }

  @override
  List<Object?> get props => [first, second, third];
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
    this.snowballs = 0,
    this.snowballProgress = 0,
    this.clicksPerSnowball = 25,
    this.maxSnowballs = 3,
    this.frozenUntil,
    this.shieldUntil,
    this.autoClickUntil,
    this.autoClickCooldownUntil,
    this.fatiguedUntil,
    this.fatigueStreakSeconds = 0,
    this.frozenBy,
  });

  final int userId;
  final int clicks;
  final int? rank;
  final String username;
  final String displayName;
  final String? pathImage;
  final IceEventNextTarget? nextTarget;
  final int snowballs;
  final int snowballProgress;
  final int clicksPerSnowball;
  final int maxSnowballs;
  final DateTime? frozenUntil;
  final DateTime? shieldUntil;
  final DateTime? autoClickUntil;
  final DateTime? autoClickCooldownUntil;
  final DateTime? fatiguedUntil;
  final int fatigueStreakSeconds;
  final String? frozenBy;

  String get effectiveName =>
      displayName.trim().isNotEmpty ? displayName.trim() : username;

  String? get avatarUrl {
    final p = pathImage?.trim();
    if (p == null || p.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(p);
    return resolved.isEmpty ? null : resolved;
  }

  bool isFrozenAt(DateTime nowUtc) =>
      frozenUntil != null && frozenUntil!.isAfter(nowUtc);

  bool hasShieldAt(DateTime nowUtc) =>
      shieldUntil != null && shieldUntil!.isAfter(nowUtc);

  bool hasAutoClickAt(DateTime nowUtc) =>
      autoClickUntil != null && autoClickUntil!.isAfter(nowUtc);

  bool isAutoClickOnCooldownAt(DateTime nowUtc) =>
      autoClickCooldownUntil != null && autoClickCooldownUntil!.isAfter(nowUtc);

  bool isFatiguedAt(DateTime nowUtc) =>
      fatiguedUntil != null && fatiguedUntil!.isAfter(nowUtc);

  IceEventMe copyWith({
    int? clicks,
    int? rank,
    IceEventNextTarget? nextTarget,
    int? snowballs,
    int? snowballProgress,
    int? clicksPerSnowball,
    int? maxSnowballs,
    DateTime? frozenUntil,
    bool clearFrozenUntil = false,
    DateTime? shieldUntil,
    bool clearShieldUntil = false,
    DateTime? autoClickUntil,
    bool clearAutoClickUntil = false,
    DateTime? autoClickCooldownUntil,
    bool clearAutoClickCooldownUntil = false,
    DateTime? fatiguedUntil,
    bool clearFatiguedUntil = false,
    int? fatigueStreakSeconds,
    String? frozenBy,
    bool clearFrozenBy = false,
  }) {
    return IceEventMe(
      userId: userId,
      clicks: clicks ?? this.clicks,
      rank: rank ?? this.rank,
      username: username,
      displayName: displayName,
      pathImage: pathImage,
      nextTarget: nextTarget ?? this.nextTarget,
      snowballs: snowballs ?? this.snowballs,
      snowballProgress: snowballProgress ?? this.snowballProgress,
      clicksPerSnowball: clicksPerSnowball ?? this.clicksPerSnowball,
      maxSnowballs: maxSnowballs ?? this.maxSnowballs,
      frozenUntil: clearFrozenUntil ? null : (frozenUntil ?? this.frozenUntil),
      shieldUntil: clearShieldUntil ? null : (shieldUntil ?? this.shieldUntil),
      autoClickUntil: clearAutoClickUntil
          ? null
          : (autoClickUntil ?? this.autoClickUntil),
      autoClickCooldownUntil: clearAutoClickCooldownUntil
          ? null
          : (autoClickCooldownUntil ?? this.autoClickCooldownUntil),
      fatiguedUntil: clearFatiguedUntil
          ? null
          : (fatiguedUntil ?? this.fatiguedUntil),
      fatigueStreakSeconds: fatigueStreakSeconds ?? this.fatigueStreakSeconds,
      frozenBy: clearFrozenBy ? null : (frozenBy ?? this.frozenBy),
    );
  }

  static DateTime? _parseUtc(dynamic v) {
    if (v == null) return null;
    final raw = v.toString().trim();
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toUtc();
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
      snowballs: DataParser.parseInt(map['snowballs']) ?? 0,
      snowballProgress: DataParser.parseInt(map['snowballProgress']) ?? 0,
      clicksPerSnowball: DataParser.parseInt(map['clicksPerSnowball']) ?? 25,
      maxSnowballs: DataParser.parseInt(map['maxSnowballs']) ?? 3,
      frozenUntil: _parseUtc(map['frozenUntil']),
      shieldUntil: _parseUtc(map['shieldUntil']),
      autoClickUntil: _parseUtc(map['autoClickUntil']),
      autoClickCooldownUntil: _parseUtc(map['autoClickCooldownUntil']),
      fatiguedUntil: _parseUtc(map['fatiguedUntil']),
      fatigueStreakSeconds: DataParser.parseInt(map['fatigueStreakSeconds']) ?? 0,
      frozenBy: map['frozenBy']?.toString(),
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
    snowballs,
    snowballProgress,
    clicksPerSnowball,
    maxSnowballs,
    frozenUntil,
    shieldUntil,
    autoClickUntil,
    autoClickCooldownUntil,
    fatiguedUntil,
    fatigueStreakSeconds,
    frozenBy,
  ];
}

class IceCubeBalance extends Equatable {
  const IceCubeBalance({
    this.clicksPerSnowball = 25,
    this.maxSnowballs = 3,
    this.freezeSeconds = 15,
    this.extendFreezeSeconds = 1,
    this.shieldAfterFreezeSeconds = 45,
    this.shieldReduceSeconds = 3,
    this.selfShieldCost = 3,
    this.selfShieldSeconds = 25,
    this.autoClickCost = 0,
    this.autoClickSeconds = 300,
    this.autoClickCooldownSeconds = 600,
    this.fatigueLimitSeconds = 600,
    this.fatigueRestSeconds = 300,
    this.fatigueBreakSeconds = 30,
  });

  final int clicksPerSnowball;
  final int maxSnowballs;
  final int freezeSeconds;
  final int extendFreezeSeconds;
  final int shieldAfterFreezeSeconds;
  final int shieldReduceSeconds;
  final int selfShieldCost;
  final int selfShieldSeconds;
  final int autoClickCost;
  final int autoClickSeconds;
  final int autoClickCooldownSeconds;
  final int fatigueLimitSeconds;
  final int fatigueRestSeconds;
  final int fatigueBreakSeconds;

  static String formatShortDuration(int seconds) =>
      seconds % 60 == 0 ? '${seconds ~/ 60}м' : '$secondsс';

  String get autoClickDurationLabel => formatShortDuration(autoClickSeconds);
  String get fatigueLimitLabel => formatShortDuration(fatigueLimitSeconds);
  String get fatigueRestLabel => formatShortDuration(fatigueRestSeconds);

  factory IceCubeBalance.fromMap(Map<String, dynamic> map) {
    return IceCubeBalance(
      clicksPerSnowball: DataParser.parseInt(map['clicksPerSnowball']) ?? 25,
      maxSnowballs: DataParser.parseInt(map['maxSnowballs']) ?? 3,
      freezeSeconds: DataParser.parseInt(map['freezeSeconds']) ?? 15,
      extendFreezeSeconds: DataParser.parseInt(map['extendFreezeSeconds']) ?? 1,
      shieldAfterFreezeSeconds:
          DataParser.parseInt(map['shieldAfterFreezeSeconds']) ?? 45,
      shieldReduceSeconds: DataParser.parseInt(map['shieldReduceSeconds']) ?? 3,
      selfShieldCost: DataParser.parseInt(map['selfShieldCost']) ?? 3,
      selfShieldSeconds: DataParser.parseInt(map['selfShieldSeconds']) ?? 25,
      autoClickCost: DataParser.parseInt(map['autoClickCost']) ?? 0,
      autoClickSeconds: DataParser.parseInt(map['autoClickSeconds']) ?? 300,
      autoClickCooldownSeconds:
          DataParser.parseInt(map['autoClickCooldownSeconds']) ?? 600,
      fatigueLimitSeconds:
          DataParser.parseInt(map['fatigueLimitSeconds']) ?? 600,
      fatigueRestSeconds:
          DataParser.parseInt(map['fatigueRestSeconds']) ?? 300,
      fatigueBreakSeconds:
          DataParser.parseInt(map['fatigueBreakSeconds']) ?? 30,
    );
  }

  @override
  List<Object?> get props => [
    clicksPerSnowball,
    maxSnowballs,
    freezeSeconds,
    extendFreezeSeconds,
    shieldAfterFreezeSeconds,
    shieldReduceSeconds,
    selfShieldCost,
    selfShieldSeconds,
    autoClickCost,
    autoClickSeconds,
    autoClickCooldownSeconds,
    fatigueLimitSeconds,
    fatigueRestSeconds,
    fatigueBreakSeconds,
  ];
}

class IceEventInfo extends Equatable {
  static const int defaultCooldownMs = 300;

  static String formatCooldownSeconds(int ms) {
    final safeMs = ms > 0 ? ms : defaultCooldownMs;
    return (safeMs / 1000)
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'\.?0+$'), '');
  }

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
    this.secondUserId,
    this.thirdUserId,
    this.totalParticipants = 0,
    this.activeNow = 0,
    this.winner,
    this.podium,
    this.lastHitter,
    this.rewards = const IceEventRewards(),
    this.balance = const IceCubeBalance(),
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
  final int? secondUserId;
  final int? thirdUserId;
  final int totalParticipants;
  final int activeNow;
  final IceEventUser? winner;
  final IceEventPodium? podium;
  final IceEventUser? lastHitter;
  final IceEventRewards rewards;
  final IceCubeBalance balance;
  final IceEventMe? me;

  bool get isActive => status == IceEventStatus.active;
  bool get isCompleted => status == IceEventStatus.completed;
  bool get isExpired => status == IceEventStatus.expired;

  int get effectiveCooldownMs =>
      cooldownMs > 0 ? cooldownMs : defaultCooldownMs;

  String get cooldownSecondsLabel => formatCooldownSeconds(effectiveCooldownMs);

  int get remainingClicks =>
      targetClicks > totalClicks ? targetClicks - totalClicks : 0;

  double get computedProgress => targetClicks <= 0
      ? 0.0
      : (totalClicks / targetClicks).clamp(0.0, 1.0);

  double get computedPercent => targetClicks <= 0
      ? progressPercent.clamp(0.0, 100.0)
      : ((totalClicks / targetClicks) * 100.0).clamp(0.0, 100.0);

  /// Призовое место текущего пользователя на подиуме (`1`, `2`, `3`) или `null`.
  int? get currentUserPodiumPlace {
    final myId = me?.userId;
    if (myId == null || myId <= 0) return null;
    final firstId = podium?.first?.userId ?? winner?.userId ?? winnerUserId;
    if (firstId != null && firstId == myId) return 1;
    final secondId = podium?.second?.userId ?? secondUserId;
    if (secondId != null && secondId == myId) return 2;
    final thirdId = podium?.third?.userId ?? thirdUserId;
    if (thirdId != null && thirdId == myId) return 3;
    return null;
  }

  bool get isCurrentUserWinner => currentUserPodiumPlace == 1;

  IceEventInfo copyWith({
    IceEventStatus? status,
    int? targetClicks,
    int? totalClicks,
    double? progressPercent,
    int? cooldownMs,
    int? totalParticipants,
    int? activeNow,
    IceEventUser? winner,
    IceEventPodium? podium,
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
    final nextPodium = podium ?? this.podium;
    final nextWinner = winner ?? nextPodium?.first ?? this.winner;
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
      winnerUserId: nextWinner?.userId ?? winnerUserId,
      secondUserId: nextPodium?.second?.userId ?? secondUserId,
      thirdUserId: nextPodium?.third?.userId ?? thirdUserId,
      totalParticipants: totalParticipants ?? this.totalParticipants,
      activeNow: activeNow ?? this.activeNow,
      winner: nextWinner,
      podium: nextPodium,
      lastHitter: lastHitter ?? this.lastHitter,
      rewards: rewards,
      balance: balance,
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
    final rawPodium = map['podium'];
    final rawLastHitter = map['lastHitter'];
    final rawRewards = map['rewards'];
    final rawBalance = map['balance'];
    final rawMe = map['me'];

    final parsedPodium = rawPodium is Map
        ? IceEventPodium.fromMap(Map<String, dynamic>.from(rawPodium))
        : null;
    final parsedWinner = rawWinner is Map
        ? IceEventUser.fromMap(Map<String, dynamic>.from(rawWinner))
        : parsedPodium?.first;

    return IceEventInfo(
      id: DataParser.parseInt(map['id']) ?? 0,
      title: (map['title'] ?? 'Ледяной куб').toString(),
      status: IceEventStatus.fromString(map['status']?.toString()),
      targetClicks: targetClicks > 0 ? targetClicks : 1000000,
      totalClicks: totalClicks,
      progressPercent: parsedPercent.clamp(0.0, 100.0),
      cooldownMs: DataParser.parseInt(map['cooldownMs']) ?? defaultCooldownMs,
      durationDays: DataParser.parseInt(map['durationDays']) ?? 14,
      startedAt: _parseDate(map['startedAt']),
      endsAt: _parseDate(map['endsAt']),
      completedAt: _parseDate(map['completedAt']),
      rewardsDistributed:
          DataParser.parseBool(map['rewardsDistributed']) ?? false,
      isVisible: DataParser.parseBool(map['isVisible']) ?? true,
      winnerUserId: DataParser.parseInt(map['winnerUserId']),
      secondUserId: DataParser.parseInt(map['secondUserId']),
      thirdUserId: DataParser.parseInt(map['thirdUserId']),
      totalParticipants: DataParser.parseInt(map['totalParticipants']) ?? 0,
      activeNow: DataParser.parseInt(map['activeNow']) ?? 0,
      winner: parsedWinner,
      podium: parsedPodium,
      lastHitter: rawLastHitter is Map
          ? IceEventUser.fromMap(Map<String, dynamic>.from(rawLastHitter))
          : null,
      rewards: rawRewards is Map
          ? IceEventRewards.fromMap(Map<String, dynamic>.from(rawRewards))
          : const IceEventRewards(),
      balance: rawBalance is Map
          ? IceCubeBalance.fromMap(Map<String, dynamic>.from(rawBalance))
          : const IceCubeBalance(),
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
    secondUserId,
    thirdUserId,
    totalParticipants,
    activeNow,
    winner,
    podium,
    lastHitter,
    rewards,
    balance,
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
    this.podium,
    this.user,
    this.snowballs,
    this.snowballProgress,
    this.clicksPerSnowball,
    this.maxSnowballs,
    this.earnedSnowball = false,
    this.fatigueStreakSeconds,
    this.fatiguedUntil,
  });

  final bool ok;
  final int eventId;
  final int totalClicks;
  final int targetClicks;
  final int userClicks;
  final int cooldownMs;
  final bool completed;
  final IceEventUser? winner;
  final IceEventPodium? podium;
  final IceEventUser? user;
  final int? snowballs;
  final int? snowballProgress;
  final int? clicksPerSnowball;
  final int? maxSnowballs;
  final bool earnedSnowball;
  final int? fatigueStreakSeconds;
  final DateTime? fatiguedUntil;

  factory IceEventClickResult.fromMap(Map<String, dynamic> map) {
    final rawWinner = map['winner'];
    final rawPodium = map['podium'];
    final rawUser = map['user'];
    final rawFatiguedUntil = map['fatiguedUntil']?.toString().trim();
    final parsedPodium = rawPodium is Map
        ? IceEventPodium.fromMap(Map<String, dynamic>.from(rawPodium))
        : null;
    return IceEventClickResult(
      ok: DataParser.parseBool(map['ok']) ?? true,
      eventId: DataParser.parseInt(map['eventId']) ?? 0,
      totalClicks: DataParser.parseInt(map['totalClicks']) ?? 0,
      targetClicks: DataParser.parseInt(map['targetClicks']) ?? 1000000,
      userClicks: DataParser.parseInt(map['userClicks']) ?? 0,
      cooldownMs:
          DataParser.parseInt(map['cooldownMs']) ??
          IceEventInfo.defaultCooldownMs,
      completed: DataParser.parseBool(map['completed']) ?? false,
      winner: rawWinner is Map
          ? IceEventUser.fromMap(Map<String, dynamic>.from(rawWinner))
          : parsedPodium?.first,
      podium: parsedPodium,
      user: rawUser is Map
          ? IceEventUser.fromMap(Map<String, dynamic>.from(rawUser))
          : null,
      snowballs: DataParser.parseInt(map['snowballs']),
      snowballProgress: DataParser.parseInt(map['snowballProgress']),
      clicksPerSnowball: DataParser.parseInt(map['clicksPerSnowball']),
      maxSnowballs: DataParser.parseInt(map['maxSnowballs']),
      earnedSnowball: DataParser.parseBool(map['earnedSnowball']) ?? false,
      fatigueStreakSeconds: DataParser.parseInt(map['fatigueStreakSeconds']),
      fatiguedUntil: (rawFatiguedUntil != null && rawFatiguedUntil.isNotEmpty)
          ? DateTime.tryParse(rawFatiguedUntil)?.toUtc()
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
    podium,
    user,
    snowballs,
    snowballProgress,
    clicksPerSnowball,
    maxSnowballs,
    earnedSnowball,
    fatigueStreakSeconds,
    fatiguedUntil,
  ];
}

class IceEventSnowballResult extends Equatable {
  const IceEventSnowballResult({
    required this.ok,
    required this.eventId,
    required this.targetUserId,
    this.attacker,
    this.target,
    required this.attackerSnowballs,
    this.frozenUntil,
    this.shieldUntil,
    this.freezeSeconds = 15,
    this.extended = false,
    this.addedSeconds = 15,
    this.mode = 'freeze',
    this.shieldReduced = false,
    this.shieldBroken = false,
    this.reducedSeconds = 3,
    this.shieldSeconds = 0,
  });

  final bool ok;
  final int eventId;
  final int targetUserId;
  final IceEventUser? attacker;
  final IceEventUser? target;
  final int attackerSnowballs;
  final DateTime? frozenUntil;
  final DateTime? shieldUntil;
  final int freezeSeconds;
  final bool extended;
  final int addedSeconds;
  final String mode;
  final bool shieldReduced;
  final bool shieldBroken;
  final int reducedSeconds;
  final int shieldSeconds;

  bool get isShieldHit => mode == 'shield_hit' || shieldReduced;

  factory IceEventSnowballResult.fromMap(Map<String, dynamic> map) {
    DateTime? parseUtc(dynamic v) {
      if (v == null) return null;
      final s = v.toString().trim();
      return s.isEmpty ? null : DateTime.tryParse(s)?.toUtc();
    }

    final rawAttacker = map['attacker'];
    final rawTarget = map['target'];
    final extended = DataParser.parseBool(map['extended']) ?? false;
    final shieldReduced = DataParser.parseBool(map['shieldReduced']) ?? false;
    final shieldBroken = DataParser.parseBool(map['shieldBroken']) ?? false;
    final freezeSeconds = DataParser.parseInt(map['freezeSeconds']) ?? 15;
    final addedSeconds =
        DataParser.parseInt(map['addedSeconds']) ??
        (extended ? 1 : freezeSeconds);
    final reducedSeconds = DataParser.parseInt(map['reducedSeconds']) ?? 3;
    final shieldSeconds = DataParser.parseInt(map['shieldSeconds']) ?? 0;
    final rawMode = map['mode']?.toString().trim();
    final mode = (rawMode != null && rawMode.isNotEmpty)
        ? rawMode
        : (shieldReduced ? 'shield_hit' : (extended ? 'extend' : 'freeze'));

    return IceEventSnowballResult(
      ok: DataParser.parseBool(map['ok']) ?? true,
      eventId: DataParser.parseInt(map['eventId']) ?? 0,
      targetUserId: DataParser.parseInt(map['targetUserId']) ?? 0,
      attacker: rawAttacker is Map
          ? IceEventUser.fromMap(Map<String, dynamic>.from(rawAttacker))
          : null,
      target: rawTarget is Map
          ? IceEventUser.fromMap(Map<String, dynamic>.from(rawTarget))
          : null,
      attackerSnowballs: DataParser.parseInt(map['attackerSnowballs']) ?? 0,
      frozenUntil: parseUtc(map['frozenUntil']),
      shieldUntil: parseUtc(map['shieldUntil']),
      freezeSeconds: freezeSeconds,
      extended: extended,
      addedSeconds: addedSeconds,
      mode: mode,
      shieldReduced: shieldReduced,
      shieldBroken: shieldBroken,
      reducedSeconds: reducedSeconds,
      shieldSeconds: shieldSeconds,
    );
  }

  @override
  List<Object?> get props => [
    ok,
    eventId,
    targetUserId,
    attacker,
    target,
    attackerSnowballs,
    frozenUntil,
    shieldUntil,
    freezeSeconds,
    extended,
    addedSeconds,
    mode,
    shieldReduced,
    shieldBroken,
    reducedSeconds,
    shieldSeconds,
  ];
}

class IceEventSelfShieldResult extends Equatable {
  const IceEventSelfShieldResult({
    required this.ok,
    required this.eventId,
    required this.snowballs,
    this.shieldUntil,
    required this.shieldSeconds,
    this.addedSeconds = 25,
    this.cost = 3,
  });

  final bool ok;
  final int eventId;
  final int snowballs;
  final DateTime? shieldUntil;
  final int shieldSeconds;
  final int addedSeconds;
  final int cost;

  factory IceEventSelfShieldResult.fromMap(Map<String, dynamic> map) {
    final rawUntil = map['shieldUntil']?.toString().trim();
    return IceEventSelfShieldResult(
      ok: DataParser.parseBool(map['ok']) ?? true,
      eventId: DataParser.parseInt(map['eventId']) ?? 0,
      snowballs: DataParser.parseInt(map['snowballs']) ?? 0,
      shieldUntil: (rawUntil != null && rawUntil.isNotEmpty)
          ? DateTime.tryParse(rawUntil)?.toUtc()
          : null,
      shieldSeconds: DataParser.parseInt(map['shieldSeconds']) ?? 25,
      addedSeconds: DataParser.parseInt(map['addedSeconds']) ?? 25,
      cost: DataParser.parseInt(map['cost']) ?? 3,
    );
  }

  @override
  List<Object?> get props => [
    ok,
    eventId,
    snowballs,
    shieldUntil,
    shieldSeconds,
    addedSeconds,
    cost,
  ];
}

class IceEventAutoClickResult extends Equatable {
  const IceEventAutoClickResult({
    required this.ok,
    required this.eventId,
    this.snowballs,
    this.autoClickUntil,
    this.autoClickCooldownUntil,
    required this.autoClickSeconds,
    this.cooldownSeconds = 600,
    this.addedSeconds = 300,
    this.cost = 0,
  });

  final bool ok;
  final int eventId;
  final int? snowballs;
  final DateTime? autoClickUntil;
  final DateTime? autoClickCooldownUntil;
  final int autoClickSeconds;
  final int cooldownSeconds;
  final int addedSeconds;
  final int cost;

  factory IceEventAutoClickResult.fromMap(Map<String, dynamic> map) {
    DateTime? parseUtc(dynamic v) {
      final raw = v?.toString().trim();
      if (raw == null || raw.isEmpty) return null;
      return DateTime.tryParse(raw)?.toUtc();
    }

    return IceEventAutoClickResult(
      ok: DataParser.parseBool(map['ok']) ?? true,
      eventId: DataParser.parseInt(map['eventId']) ?? 0,
      snowballs: DataParser.parseInt(map['snowballs']),
      autoClickUntil: parseUtc(map['autoClickUntil']),
      autoClickCooldownUntil: parseUtc(map['autoClickCooldownUntil']),
      autoClickSeconds: DataParser.parseInt(map['autoClickSeconds']) ?? 300,
      cooldownSeconds: DataParser.parseInt(map['cooldownSeconds']) ?? 600,
      addedSeconds: DataParser.parseInt(map['addedSeconds']) ?? 300,
      cost: DataParser.parseInt(map['cost']) ?? 0,
    );
  }

  @override
  List<Object?> get props => [
    ok,
    eventId,
    snowballs,
    autoClickUntil,
    autoClickCooldownUntil,
    autoClickSeconds,
    cooldownSeconds,
    addedSeconds,
    cost,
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
    this.frozenUntil,
    this.shieldUntil,
  });

  final int rank;
  final int userId;
  final String username;
  final String displayName;
  final String? pathImage;
  final AvatarDecoration? avatarDecoration;
  final int clicks;
  final bool isCurrentUser;
  final DateTime? frozenUntil;
  final DateTime? shieldUntil;

  String get effectiveName =>
      displayName.trim().isNotEmpty ? displayName.trim() : username;

  String? get avatarUrl {
    final p = pathImage?.trim();
    if (p == null || p.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(p);
    return resolved.isEmpty ? null : resolved;
  }

  bool isFrozenAt(DateTime nowUtc) =>
      frozenUntil != null && frozenUntil!.isAfter(nowUtc);

  bool hasShieldAt(DateTime nowUtc) =>
      shieldUntil != null && shieldUntil!.isAfter(nowUtc);

  IceEventLeaderboardItem copyWith({
    DateTime? frozenUntil,
    DateTime? shieldUntil,
    bool clearShieldUntil = false,
  }) {
    return IceEventLeaderboardItem(
      rank: rank,
      userId: userId,
      username: username,
      displayName: displayName,
      pathImage: pathImage,
      avatarDecoration: avatarDecoration,
      clicks: clicks,
      isCurrentUser: isCurrentUser,
      frozenUntil: frozenUntil ?? this.frozenUntil,
      shieldUntil: clearShieldUntil ? null : (shieldUntil ?? this.shieldUntil),
    );
  }

  factory IceEventLeaderboardItem.fromMap(Map<String, dynamic> map) {
    DateTime? parseUtc(dynamic v) {
      if (v == null) return null;
      final s = v.toString().trim();
      return s.isEmpty ? null : DateTime.tryParse(s)?.toUtc();
    }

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
      frozenUntil: parseUtc(map['frozenUntil']),
      shieldUntil: parseUtc(map['shieldUntil']),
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
    frozenUntil,
    shieldUntil,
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
