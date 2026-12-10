part of 'bot_install_bloc.dart';

class BotInstallState extends Equatable {
  static const Object _unset = Object();

  final int? botId;
  final List<BotInstallTargetServer> servers;
  final String searchQuery;
  final Set<int> selectedServerIds;
  final bool isLoading;
  final bool isSubmitting;
  final Failure? error;
  final String? submitError;
  final int? installedCount;

  const BotInstallState({
    this.botId,
    this.servers = const [],
    this.searchQuery = '',
    this.selectedServerIds = const {},
    this.isLoading = true,
    this.isSubmitting = false,
    this.error,
    this.submitError,
    this.installedCount,
  });

  List<BotInstallTargetServer> get filteredServers {
    final q = searchQuery.trim().toLowerCase();
    if (q.isEmpty) return servers;
    return servers
        .where((server) => server.name.toLowerCase().contains(q))
        .toList();
  }

  int get availableCount => servers.where((server) => !server.installed).length;

  BotInstallState copyWith({
    Object? botId = _unset,
    List<BotInstallTargetServer>? servers,
    String? searchQuery,
    Set<int>? selectedServerIds,
    bool? isLoading,
    bool? isSubmitting,
    Object? error = _unset,
    Object? submitError = _unset,
    Object? installedCount = _unset,
  }) {
    return BotInstallState(
      botId: identical(botId, _unset) ? this.botId : botId as int?,
      servers: servers ?? this.servers,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedServerIds: selectedServerIds ?? this.selectedServerIds,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      error: identical(error, _unset) ? this.error : error as Failure?,
      submitError: identical(submitError, _unset)
          ? this.submitError
          : submitError as String?,
      installedCount: identical(installedCount, _unset)
          ? this.installedCount
          : installedCount as int?,
    );
  }

  @override
  List<Object?> get props => [
    botId,
    servers,
    searchQuery,
    selectedServerIds,
    isLoading,
    isSubmitting,
    error,
    submitError,
    installedCount,
  ];
}
