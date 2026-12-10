import 'package:bloc/bloc.dart';
import 'package:disalive/domain/enums/bot_category.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/discover_bot.dart';
import 'package:disalive/domain/repositories/bot_repository.dart';
import 'package:equatable/equatable.dart';

part 'bot_discovery_event.dart';
part 'bot_discovery_state.dart';

class BotDiscoveryBloc extends Bloc<BotDiscoveryEvent, BotDiscoveryState> {
  BotDiscoveryBloc(this._botRepository) : super(const BotDiscoveryState()) {
    on<LoadDiscoverBots>(_onLoadDiscoverBots);
    on<OpenBotChat>(_onOpenBotChat);
    on<UpdateBotServerCount>(_onUpdateBotServerCount);
    on<ClearBotDiscoveryFeedback>(_onClearFeedback);
  }

  final BotRepository _botRepository;
  int _requestVersion = 0;

  Future<void> _onLoadDiscoverBots(
    LoadDiscoverBots event,
    Emitter<BotDiscoveryState> emit,
  ) async {
    final version = ++_requestVersion;
    final nextQuery = event.query ?? state.query;
    final nextCategory = event.updateCategory
        ? event.category
        : state.selectedCategory;

    emit(
      state.copyWith(
        query: nextQuery,
        selectedCategory: nextCategory,
        isLoading: event.showLoading,
        error: null,
      ),
    );

    final result = await _botRepository.discover(
      query: nextQuery,
      category: nextCategory,
    );
    if (version != _requestVersion) return;

    result.fold(
      (failure) => emit(state.copyWith(isLoading: false, error: failure)),
      (bots) =>
          emit(state.copyWith(isLoading: false, bots: bots, error: null)),
    );
  }

  Future<void> _onOpenBotChat(
    OpenBotChat event,
    Emitter<BotDiscoveryState> emit,
  ) async {
    if (state.openingChatBotId != null) return;
    emit(
      state.copyWith(
        openingChatBotId: event.bot.id,
        openedChat: null,
        actionError: null,
      ),
    );

    final result = await _botRepository.openChat(
      botId: event.bot.id,
      botUserId: event.bot.userId,
      username: event.bot.username,
      fallbackName: event.bot.displayName,
      fallbackUser: event.bot.toInitialUser(),
    );

    result.fold(
      (failure) => emit(
        state.copyWith(
          openingChatBotId: null,
          actionError: failure.message,
        ),
      ),
      (chat) => emit(
        state.copyWith(
          openingChatBotId: null,
          openedChat: chat,
          actionError: null,
        ),
      ),
    );
  }

  void _onUpdateBotServerCount(
    UpdateBotServerCount event,
    Emitter<BotDiscoveryState> emit,
  ) {
    if (event.delta == 0) return;
    final updated = state.bots.map((bot) {
      if (bot.id != event.botId) return bot;
      final next = (bot.serverCount + event.delta).clamp(0, 1 << 30);
      return bot.copyWith(serverCount: next);
    }).toList();
    emit(state.copyWith(bots: updated));
  }

  void _onClearFeedback(
    ClearBotDiscoveryFeedback event,
    Emitter<BotDiscoveryState> emit,
  ) {
    emit(state.copyWith(openedChat: null, actionError: null));
  }
}
