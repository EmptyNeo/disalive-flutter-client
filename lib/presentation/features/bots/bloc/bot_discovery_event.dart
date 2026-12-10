part of 'bot_discovery_bloc.dart';

abstract class BotDiscoveryEvent extends Equatable {
  const BotDiscoveryEvent();

  @override
  List<Object?> get props => [];
}

class LoadDiscoverBots extends BotDiscoveryEvent {
  final String? query;
  final BotCategory? category;
  final bool updateCategory;
  final bool showLoading;

  const LoadDiscoverBots({
    this.query,
    this.category,
    this.updateCategory = false,
    this.showLoading = true,
  });

  @override
  List<Object?> get props => [query, category, updateCategory, showLoading];
}

class OpenBotChat extends BotDiscoveryEvent {
  final DiscoverBot bot;

  const OpenBotChat(this.bot);

  @override
  List<Object?> get props => [bot];
}

class UpdateBotServerCount extends BotDiscoveryEvent {
  final int botId;
  final int delta;

  const UpdateBotServerCount({required this.botId, required this.delta});

  @override
  List<Object?> get props => [botId, delta];
}

class ClearBotDiscoveryFeedback extends BotDiscoveryEvent {
  const ClearBotDiscoveryFeedback();
}
