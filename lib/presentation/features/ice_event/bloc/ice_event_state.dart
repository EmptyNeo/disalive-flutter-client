part of 'ice_event_bloc.dart';

class IceEventFlyingClick {
  const IceEventFlyingClick({
    required this.id,
    required this.isSelf,
    required this.isCritical,
    this.isAutoClick = false,
    this.user,
  });

  final int id;
  final bool isSelf;
  final bool isCritical;
  final bool isAutoClick;
  final IceEventUser? user;
}

class IceEventState extends Equatable {
  const IceEventState({
    this.isLoading = false,
    this.available = false,
    this.isAdmin = false,
    this.event,
    this.serverTimeOffset = Duration.zero,
    this.cooldownUntil,
    this.cooldownDurationMs = IceEventInfo.defaultCooldownMs,
    this.isClickInFlight = false,
    this.isScreenOpen = false,
    this.shouldPlayCompletionCutscene = false,
    this.hiddenByAdmin = false,
    this.leaderboardItems = const [],
    this.leaderboardPage = 1,
    this.leaderboardHasMore = false,
    this.isLoadingLeaderboard = false,
    this.isLoadingMoreLeaderboard = false,
    this.isEquipping = false,
    this.equippedDecoration,
    this.equipSuccessNonce = 0,
    this.throwingAtUserId,
    this.isActivatingShield = false,
    this.isActivatingAutoClick = false,
    this.earnedSnowballNonce = 0,
    this.statusNoticeMessage,
    this.statusNoticeNonce = 0,
    this.incomingFreezeNonce = 0,
    this.incomingFreezeExtended = false,
    this.incomingFreezeAddedSeconds = 15,
    this.infoToastMessage,
    this.infoToastNonce = 0,
    this.errorMessage,
    this.errorNonce = 0,
  });

  final bool isLoading;
  final bool available;
  final bool isAdmin;
  final IceEventInfo? event;
  final Duration serverTimeOffset;
  final DateTime? cooldownUntil;
  final int cooldownDurationMs;
  final bool isClickInFlight;
  final bool isScreenOpen;
  final bool shouldPlayCompletionCutscene;
  final bool hiddenByAdmin;

  final List<IceEventLeaderboardItem> leaderboardItems;
  final int leaderboardPage;
  final bool leaderboardHasMore;
  final bool isLoadingLeaderboard;
  final bool isLoadingMoreLeaderboard;

  final bool isEquipping;
  final AvatarDecoration? equippedDecoration;
  final int equipSuccessNonce;
  final int? throwingAtUserId;
  final bool isActivatingShield;
  final bool isActivatingAutoClick;
  final int earnedSnowballNonce;
  final String? statusNoticeMessage;
  final int statusNoticeNonce;
  final int incomingFreezeNonce;
  final bool incomingFreezeExtended;
  final int incomingFreezeAddedSeconds;
  final String? infoToastMessage;
  final int infoToastNonce;
  final String? errorMessage;
  final int errorNonce;

  bool get isVisibleWidget =>
      !hiddenByAdmin &&
      available &&
      event != null &&
      event!.isVisible;

  DateTime get currentServerTime =>
      DateTime.now().toUtc().add(serverTimeOffset);

  IceEventState copyWith({
    bool? isLoading,
    bool? available,
    bool? isAdmin,
    IceEventInfo? event,
    bool clearEvent = false,
    Duration? serverTimeOffset,
    DateTime? cooldownUntil,
    bool clearCooldown = false,
    int? cooldownDurationMs,
    bool? isClickInFlight,
    bool? isScreenOpen,
    bool? shouldPlayCompletionCutscene,
    bool? hiddenByAdmin,
    List<IceEventLeaderboardItem>? leaderboardItems,
    int? leaderboardPage,
    bool? leaderboardHasMore,
    bool? isLoadingLeaderboard,
    bool? isLoadingMoreLeaderboard,
    bool? isEquipping,
    AvatarDecoration? equippedDecoration,
    int? equipSuccessNonce,
    int? throwingAtUserId,
    bool clearThrowingAtUser = false,
    bool? isActivatingShield,
    bool? isActivatingAutoClick,
    int? earnedSnowballNonce,
    String? statusNoticeMessage,
    int? statusNoticeNonce,
    int? incomingFreezeNonce,
    bool? incomingFreezeExtended,
    int? incomingFreezeAddedSeconds,
    String? infoToastMessage,
    int? infoToastNonce,
    String? errorMessage,
    bool clearError = false,
    int? errorNonce,
  }) {
    return IceEventState(
      isLoading: isLoading ?? this.isLoading,
      available: available ?? this.available,
      isAdmin: isAdmin ?? this.isAdmin,
      event: clearEvent ? null : (event ?? this.event),
      serverTimeOffset: serverTimeOffset ?? this.serverTimeOffset,
      cooldownUntil: clearCooldown
          ? null
          : (cooldownUntil ?? this.cooldownUntil),
      cooldownDurationMs: cooldownDurationMs ?? this.cooldownDurationMs,
      isClickInFlight: isClickInFlight ?? this.isClickInFlight,
      isScreenOpen: isScreenOpen ?? this.isScreenOpen,
      shouldPlayCompletionCutscene:
          shouldPlayCompletionCutscene ?? this.shouldPlayCompletionCutscene,
      hiddenByAdmin: hiddenByAdmin ?? this.hiddenByAdmin,
      leaderboardItems: leaderboardItems ?? this.leaderboardItems,
      leaderboardPage: leaderboardPage ?? this.leaderboardPage,
      leaderboardHasMore: leaderboardHasMore ?? this.leaderboardHasMore,
      isLoadingLeaderboard: isLoadingLeaderboard ?? this.isLoadingLeaderboard,
      isLoadingMoreLeaderboard:
          isLoadingMoreLeaderboard ?? this.isLoadingMoreLeaderboard,
      isEquipping: isEquipping ?? this.isEquipping,
      equippedDecoration: equippedDecoration ?? this.equippedDecoration,
      equipSuccessNonce: equipSuccessNonce ?? this.equipSuccessNonce,
      throwingAtUserId: clearThrowingAtUser
          ? null
          : (throwingAtUserId ?? this.throwingAtUserId),
      isActivatingShield: isActivatingShield ?? this.isActivatingShield,
      isActivatingAutoClick:
          isActivatingAutoClick ?? this.isActivatingAutoClick,
      earnedSnowballNonce: earnedSnowballNonce ?? this.earnedSnowballNonce,
      statusNoticeMessage: statusNoticeMessage ?? this.statusNoticeMessage,
      statusNoticeNonce: statusNoticeNonce ?? this.statusNoticeNonce,
      incomingFreezeNonce: incomingFreezeNonce ?? this.incomingFreezeNonce,
      incomingFreezeExtended:
          incomingFreezeExtended ?? this.incomingFreezeExtended,
      incomingFreezeAddedSeconds:
          incomingFreezeAddedSeconds ?? this.incomingFreezeAddedSeconds,
      infoToastMessage: infoToastMessage ?? this.infoToastMessage,
      infoToastNonce: infoToastNonce ?? this.infoToastNonce,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorNonce: errorNonce ?? this.errorNonce,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    available,
    isAdmin,
    event,
    serverTimeOffset,
    cooldownUntil,
    cooldownDurationMs,
    isClickInFlight,
    isScreenOpen,
    shouldPlayCompletionCutscene,
    hiddenByAdmin,
    leaderboardItems,
    leaderboardPage,
    leaderboardHasMore,
    isLoadingLeaderboard,
    isLoadingMoreLeaderboard,
    isEquipping,
    equippedDecoration,
    equipSuccessNonce,
    throwingAtUserId,
    isActivatingShield,
    isActivatingAutoClick,
    earnedSnowballNonce,
    statusNoticeMessage,
    statusNoticeNonce,
    incomingFreezeNonce,
    incomingFreezeExtended,
    incomingFreezeAddedSeconds,
    infoToastMessage,
    infoToastNonce,
    errorMessage,
    errorNonce,
  ];
}
