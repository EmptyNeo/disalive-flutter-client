part of 'bot_chat_bloc.dart';

abstract class BotChatEvent extends Equatable {
  const BotChatEvent();

  @override
  List<Object?> get props => [];
}

class LoadBotChatCommands extends BotChatEvent {
  final int chatId;
  final bool isPersonalChat;

  const LoadBotChatCommands({
    required this.chatId,
    required this.isPersonalChat,
  });

  @override
  List<Object?> get props => [chatId, isPersonalChat];
}

class SyncBotChatMessages extends BotChatEvent {
  final List<Message> messages;

  const SyncBotChatMessages(this.messages);

  @override
  List<Object?> get props => [messages];
}

class ToggleBotReplyKeyboard extends BotChatEvent {
  const ToggleBotReplyKeyboard();
}

class HideBotReplyKeyboard extends BotChatEvent {
  const HideBotReplyKeyboard();
}

class MarkBotChatStarted extends BotChatEvent {
  const MarkBotChatStarted();
}

class SetBotPendingStart extends BotChatEvent {
  final String? payload;

  const SetBotPendingStart(this.payload);

  @override
  List<Object?> get props => [payload];
}

class CancelBotPendingStart extends BotChatEvent {
  const CancelBotPendingStart();
}
