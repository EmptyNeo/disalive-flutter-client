part of 'server_events_bloc.dart';

class ServerEventsState extends Equatable {
  const ServerEventsState({
    this.serverId,
    this.events = const [],
    this.total = 0,
    this.activeCount = 0,
    this.activeEvent,
    this.page = 1,
    this.limit = 15,
    this.hasMore = false,
    this.canManage = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isSubmitting = false,
    this.togglingEventIds = const {},
    this.dismissedBannerEventIds = const {},
    this.errorMessage,
    this.actionMessage,
    this.lastSavedEvent,
  });

  final int? serverId;
  final List<ServerEvent> events;
  final int total;
  final int activeCount;
  final ServerEvent? activeEvent;
  final int page;
  final int limit;
  final bool hasMore;
  final bool canManage;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isSubmitting;
  final Set<int> togglingEventIds;
  final Set<int> dismissedBannerEventIds;
  final String? errorMessage;
  final String? actionMessage;
  final ServerEvent? lastSavedEvent;

  ServerEvent? get visibleActiveBanner {
    final active = activeEvent;
    if (active == null || !active.isActive) return null;
    if (dismissedBannerEventIds.contains(active.id)) return null;
    return active;
  }

  ServerEventsState copyWith({
    int? serverId,
    List<ServerEvent>? events,
    int? total,
    int? activeCount,
    ServerEvent? activeEvent,
    bool clearActiveEvent = false,
    int? page,
    int? limit,
    bool? hasMore,
    bool? canManage,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isSubmitting,
    Set<int>? togglingEventIds,
    Set<int>? dismissedBannerEventIds,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? actionMessage,
    bool clearActionMessage = false,
    ServerEvent? lastSavedEvent,
    bool clearLastSavedEvent = false,
  }) {
    return ServerEventsState(
      serverId: serverId ?? this.serverId,
      events: events ?? this.events,
      total: total ?? this.total,
      activeCount: activeCount ?? this.activeCount,
      activeEvent: clearActiveEvent ? null : (activeEvent ?? this.activeEvent),
      page: page ?? this.page,
      limit: limit ?? this.limit,
      hasMore: hasMore ?? this.hasMore,
      canManage: canManage ?? this.canManage,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      togglingEventIds: togglingEventIds ?? this.togglingEventIds,
      dismissedBannerEventIds:
          dismissedBannerEventIds ?? this.dismissedBannerEventIds,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      actionMessage: clearActionMessage
          ? null
          : (actionMessage ?? this.actionMessage),
      lastSavedEvent: clearLastSavedEvent
          ? null
          : (lastSavedEvent ?? this.lastSavedEvent),
    );
  }

  @override
  List<Object?> get props => [
    serverId,
    events,
    total,
    activeCount,
    activeEvent,
    page,
    limit,
    hasMore,
    canManage,
    isLoading,
    isLoadingMore,
    isSubmitting,
    togglingEventIds,
    dismissedBannerEventIds,
    errorMessage,
    actionMessage,
    lastSavedEvent,
  ];
}
