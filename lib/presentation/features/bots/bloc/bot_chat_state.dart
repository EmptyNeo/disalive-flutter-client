part of 'bot_chat_bloc.dart';

class BotChatState extends Equatable {
  static const Object _unset = Object();

  final int? chatId;
  final List<BotCommand> commands;
  final bool isBotChat;
  final bool? hasMessages;
  final BotReplyKeyboardData? replyKeyboard;
  final bool isReplyKeyboardVisible;
  final int? lastKeyboardMessageId;
  final String? pendingStartPayload;

  const BotChatState({
    this.chatId,
    this.commands = const [],
    this.isBotChat = false,
    this.hasMessages,
    this.replyKeyboard,
    this.isReplyKeyboardVisible = false,
    this.lastKeyboardMessageId,
    this.pendingStartPayload,
  });

  bool get hasReplyKeyboard => replyKeyboard?.hasButtons == true;
  bool get hasCommands => commands.isNotEmpty;
  bool get hasPendingStartPayload =>
      pendingStartPayload != null && pendingStartPayload!.isNotEmpty;
  bool get shouldShowStartPanel =>
      hasPendingStartPayload || (isBotChat && hasMessages == false);
  bool get canCancelStartPanel =>
      hasPendingStartPayload && hasMessages == true;
  String get startCommand =>
      hasPendingStartPayload ? '/start $pendingStartPayload' : '/start';

  BotChatState copyWith({
    Object? chatId = _unset,
    List<BotCommand>? commands,
    bool? isBotChat,
    Object? hasMessages = _unset,
    Object? replyKeyboard = _unset,
    bool? isReplyKeyboardVisible,
    Object? lastKeyboardMessageId = _unset,
    Object? pendingStartPayload = _unset,
  }) {
    return BotChatState(
      chatId: identical(chatId, _unset) ? this.chatId : chatId as int?,
      commands: commands ?? this.commands,
      isBotChat: isBotChat ?? this.isBotChat,
      hasMessages: identical(hasMessages, _unset)
          ? this.hasMessages
          : hasMessages as bool?,
      replyKeyboard: identical(replyKeyboard, _unset)
          ? this.replyKeyboard
          : replyKeyboard as BotReplyKeyboardData?,
      isReplyKeyboardVisible:
          isReplyKeyboardVisible ?? this.isReplyKeyboardVisible,
      lastKeyboardMessageId: identical(lastKeyboardMessageId, _unset)
          ? this.lastKeyboardMessageId
          : lastKeyboardMessageId as int?,
      pendingStartPayload: identical(pendingStartPayload, _unset)
          ? this.pendingStartPayload
          : pendingStartPayload as String?,
    );
  }

  @override
  List<Object?> get props => [
    chatId,
    commands,
    isBotChat,
    hasMessages,
    replyKeyboard,
    isReplyKeyboardVisible,
    lastKeyboardMessageId,
    pendingStartPayload,
  ];
}
