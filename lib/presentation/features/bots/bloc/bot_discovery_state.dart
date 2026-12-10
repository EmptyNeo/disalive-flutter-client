part of 'bot_discovery_bloc.dart';

class BotDiscoveryState extends Equatable {
  static const Object _unset = Object();

  final List<DiscoverBot> bots;
  final BotCategory? selectedCategory;
  final String query;
  final bool isLoading;
  final Failure? error;
  final int? openingChatBotId;
  final Chat? openedChat;
  final String? actionError;

  const BotDiscoveryState({
    this.bots = const [],
    this.selectedCategory,
    this.query = '',
    this.isLoading = true,
    this.error,
    this.openingChatBotId,
    this.openedChat,
    this.actionError,
  });

  BotDiscoveryState copyWith({
    List<DiscoverBot>? bots,
    Object? selectedCategory = _unset,
    String? query,
    bool? isLoading,
    Object? error = _unset,
    Object? openingChatBotId = _unset,
    Object? openedChat = _unset,
    Object? actionError = _unset,
  }) {
    return BotDiscoveryState(
      bots: bots ?? this.bots,
      selectedCategory: identical(selectedCategory, _unset)
          ? this.selectedCategory
          : selectedCategory as BotCategory?,
      query: query ?? this.query,
      isLoading: isLoading ?? this.isLoading,
      error: identical(error, _unset) ? this.error : error as Failure?,
      openingChatBotId: identical(openingChatBotId, _unset)
          ? this.openingChatBotId
          : openingChatBotId as int?,
      openedChat: identical(openedChat, _unset)
          ? this.openedChat
          : openedChat as Chat?,
      actionError: identical(actionError, _unset)
          ? this.actionError
          : actionError as String?,
    );
  }

  @override
  List<Object?> get props => [
    bots,
    selectedCategory,
    query,
    isLoading,
    error,
    openingChatBotId,
    openedChat,
    actionError,
  ];
}
