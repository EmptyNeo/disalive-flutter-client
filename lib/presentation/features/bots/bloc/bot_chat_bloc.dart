import 'package:bloc/bloc.dart';
import 'package:disalive/domain/models/bot_chat_commands.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/message_additional_data.dart';
import 'package:disalive/domain/repositories/bot_repository.dart';
import 'package:equatable/equatable.dart';

part 'bot_chat_event.dart';
part 'bot_chat_state.dart';

class BotChatBloc extends Bloc<BotChatEvent, BotChatState> {
  BotChatBloc(this._botRepository) : super(const BotChatState()) {
    on<LoadBotChatCommands>(_onLoadCommands);
    on<SyncBotChatMessages>(_onSyncMessages);
    on<ToggleBotReplyKeyboard>(_onToggleReplyKeyboard);
    on<HideBotReplyKeyboard>(_onHideReplyKeyboard);
    on<MarkBotChatStarted>(_onMarkStarted);
    on<SetBotPendingStart>(_onSetPendingStart);
    on<CancelBotPendingStart>(_onCancelPendingStart);
  }

  static final RegExp _validStartPayload = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');

  final BotRepository _botRepository;
  int _loadVersion = 0;

  Future<void> _onLoadCommands(
    LoadBotChatCommands event,
    Emitter<BotChatState> emit,
  ) async {
    final version = ++_loadVersion;
    if (!event.isPersonalChat || event.chatId <= 0) {
      emit(
        state.copyWith(
          chatId: event.chatId,
          commands: const [],
          isBotChat: false,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        chatId: event.chatId,
        commands: const [],
        isBotChat: false,
      ),
    );

    final result = await _botRepository.getMyCommands(event.chatId);
    if (version != _loadVersion) return;

    result.fold(
      (_) => emit(
        state.copyWith(
          chatId: event.chatId,
          commands: const [],
          isBotChat: false,
        ),
      ),
      (info) => emit(
        state.copyWith(
          chatId: event.chatId,
          commands: info.commands,
          isBotChat: info.isBotChat,
        ),
      ),
    );
  }

  void _onSyncMessages(
    SyncBotChatMessages event,
    Emitter<BotChatState> emit,
  ) {
    final hasMessages = event.messages.isNotEmpty;
    final serverMessages = event.messages
        .where((message) => (message.id ?? 0) > 0)
        .toList()
      ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));

    BotReplyKeyboardData? latestKeyboard;
    int? latestKeyboardMessageId;
    for (final message in serverMessages) {
      final keyboard = message.additionalData?.replyKeyboard;
      if (keyboard != null) {
        latestKeyboard = keyboard;
        latestKeyboardMessageId = message.id;
      }
    }

    if (latestKeyboard == null || latestKeyboardMessageId == null) {
      if (state.hasMessages != hasMessages) {
        emit(state.copyWith(hasMessages: hasMessages));
      }
      return;
    }

    if (state.lastKeyboardMessageId != null &&
        latestKeyboardMessageId <= state.lastKeyboardMessageId!) {
      if (state.hasMessages != hasMessages) {
        emit(state.copyWith(hasMessages: hasMessages));
      }
      return;
    }

    if (latestKeyboard.remove || !latestKeyboard.hasButtons) {
      emit(
        state.copyWith(
          hasMessages: hasMessages,
          replyKeyboard: null,
          isReplyKeyboardVisible: false,
          lastKeyboardMessageId: latestKeyboardMessageId,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        hasMessages: hasMessages,
        replyKeyboard: latestKeyboard,
        isReplyKeyboardVisible: true,
        lastKeyboardMessageId: latestKeyboardMessageId,
      ),
    );
  }

  void _onToggleReplyKeyboard(
    ToggleBotReplyKeyboard event,
    Emitter<BotChatState> emit,
  ) {
    if (!state.hasReplyKeyboard) return;
    emit(state.copyWith(isReplyKeyboardVisible: !state.isReplyKeyboardVisible));
  }

  void _onHideReplyKeyboard(
    HideBotReplyKeyboard event,
    Emitter<BotChatState> emit,
  ) {
    if (!state.isReplyKeyboardVisible) return;
    emit(state.copyWith(isReplyKeyboardVisible: false));
  }

  void _onMarkStarted(
    MarkBotChatStarted event,
    Emitter<BotChatState> emit,
  ) {
    emit(state.copyWith(hasMessages: true, pendingStartPayload: null));
  }

  void _onSetPendingStart(
    SetBotPendingStart event,
    Emitter<BotChatState> emit,
  ) {
    final trimmed = event.payload?.trim();
    final valid =
        trimmed != null && _validStartPayload.hasMatch(trimmed) ? trimmed : null;
    emit(state.copyWith(pendingStartPayload: valid));
  }

  void _onCancelPendingStart(
    CancelBotPendingStart event,
    Emitter<BotChatState> emit,
  ) {
    if (state.pendingStartPayload == null) return;
    emit(state.copyWith(pendingStartPayload: null));
  }
}
