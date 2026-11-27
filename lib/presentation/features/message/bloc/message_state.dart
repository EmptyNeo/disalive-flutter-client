// lib/presentation/features/message/bloc/message_state.dart
part of 'message_bloc.dart';

@immutable
abstract class MessageState {
  int? get chatId;
}

enum BotButtonPressStatus { pending, failure }

class BotButtonPressResult {
  const BotButtonPressResult(this.status, [this.error]);
  final BotButtonPressStatus status;
  final String? error;
}

String botButtonPressKey(int messageId, int row, int button) =>
    '$messageId:$row:$button';

class MessageInitial extends MessageState {
  @override
  int? get chatId => null;
}

class MessageLoading extends MessageState {
  MessageLoading(this.chatId);

  @override
  final int chatId;
}

class MessageLoaded extends MessageState {
  @override
  final int chatId;
  final List<Message> messages;
  final List<HistoryAction> actions;
  final bool isLoadingMore;
  final bool isLoadingNewer;
  final bool hasMoreMessages;
  final bool hasNewerMessages;
  final MessageSelection? selection;
  final Map<String, BotButtonPressResult> botButtonPresses;
  bool get isSelecting => selection != null;
  Set<int> get selectedMessageIds => selection?.messageIds ?? const <int>{};

  MessageLoaded({
    required this.chatId,
    required this.messages,
    required this.actions,
    this.isLoadingMore = false,
    this.isLoadingNewer = false,
    this.hasMoreMessages = true,
    this.hasNewerMessages = true,
    this.selection,
    this.botButtonPresses = const {},
  });

  MessageLoaded copyWith({
    List<Message>? messages,
    List<HistoryAction>? actions,
    bool? isLoadingMore,
    bool? isLoadingNewer,
    bool? hasMoreMessages,
    bool? hasNewerMessages,
    MessageSelection? selection,
    bool clearSelection = false,
    Map<String, BotButtonPressResult>? botButtonPresses,
  }) {
    return MessageLoaded(
      chatId: chatId,
      messages: messages ?? this.messages,
      actions: actions ?? this.actions,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isLoadingNewer: isLoadingNewer ?? this.isLoadingNewer,
      hasMoreMessages: hasMoreMessages ?? this.hasMoreMessages,
      hasNewerMessages: hasNewerMessages ?? this.hasNewerMessages,
      selection: clearSelection ? null : selection ?? this.selection,
      botButtonPresses: botButtonPresses ?? this.botButtonPresses,
    );
  }
}

@immutable
class MessageSelection {
  const MessageSelection(this.messageIds);

  final Set<int> messageIds;
}

class MessageFailure extends MessageState {
  @override
  final int chatId;
  final Failure error;

  MessageFailure(this.error, this.chatId);
}
