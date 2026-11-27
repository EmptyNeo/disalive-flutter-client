// lib/presentation/features/message/bloc/message_event.dart
part of 'message_bloc.dart';

@immutable
abstract class MessageEvent {}

class PressBotButton extends MessageEvent {
  PressBotButton({
    required this.chatId,
    required this.messageId,
    required this.row,
    required this.button,
  });

  final int chatId;
  final int messageId;
  final int row;
  final int button;
}

class StartMessageSelection extends MessageEvent {
  StartMessageSelection(this.chatId, this.messageId);
  final int chatId;
  final int messageId;
}

class SetMessageSelected extends MessageEvent {
  SetMessageSelected(this.chatId, this.messageId, this.selected);
  final int chatId;
  final int messageId;
  final bool selected;
}

class SelectAllLoadedMessages extends MessageEvent {
  SelectAllLoadedMessages(this.chatId);
  final int chatId;
}

class StopMessageSelection extends MessageEvent {
  StopMessageSelection(this.chatId);
  final int chatId;
}

class DeleteSelectedMessages extends MessageEvent {
  DeleteSelectedMessages({
    required this.chatId,
    required this.entityId,
    required this.entityType,
    required this.currentUserId,
    required this.canManageMessages,
  });
  final int chatId;
  final int entityId;
  final EntityType entityType;
  final int currentUserId;
  final bool canManageMessages;
}

class RestoreChatMessages extends MessageEvent {
  RestoreChatMessages({
    required this.chatId,
    required this.entityId,
    required this.entityType,
    required this.previousState,
  });

  final int chatId;
  final int entityId;
  final EntityType entityType;
  final MessageLoaded previousState;
}

class UpsertHistoryAction extends MessageEvent {
  final int chatId;
  final HistoryAction action;

  UpsertHistoryAction({required this.chatId, required this.action});
}

class MessagePinUpdated extends MessageEvent {
  MessagePinUpdated({
    required this.chatId,
    required this.messageId,
    required this.isPinned,
  });

  final int chatId;
  final int messageId;
  final bool isPinned;
}

class GetMessages extends MessageEvent {
  final int chatId;
  final int entityId;
  final EntityType entityType;
  final int lastIdMessage;
  final int limit;
  final int? aroundId;
  final int? newerThanId;
  final String? searchQuery;
  final bool showed;

  GetMessages({
    required this.chatId,
    required this.entityId,
    required this.entityType,
    required this.lastIdMessage,
    this.limit = 25,
    this.newerThanId,
    this.aroundId,
    this.searchQuery,
    this.showed = true,
  });
}

// В MessageEvent:
class CreateMessage extends MessageEvent {
  final int chatId;
  final int entityId;
  final EntityType entityType;
  final String localGeneratedId;
  final Message message;
  final SymbolData? symbolData;
  final bool isWs;

  CreateMessage({
    required this.chatId,
    required this.entityId,
    required this.entityType,
    required this.localGeneratedId,
    required this.message,
    this.symbolData,
    this.isWs = false,
  });
}

class UpdateMessage extends MessageEvent {
  final int chatId;
  final int entityId;
  final EntityType entityType;
  final Message message;
  final bool isWs;

  UpdateMessage({
    required this.chatId,
    required this.entityId,
    required this.entityType,
    required this.message,
    this.isWs = false,
  });
}
// lib/presentation/features/message/bloc/message_event.dart

class DeleteMessage extends MessageEvent {
  final int chatId;
  final int entityId;
  final EntityType entityType;
  final int? messageId;
  final String? localGeneratedId;
  final bool isWs;

  DeleteMessage({
    required this.chatId,
    required this.entityId,
    required this.entityType,
    this.messageId,
    this.localGeneratedId,
    this.isWs = false,
  });
}

class ToggleReaction extends MessageEvent {
  final int chatId;
  final int entityId;
  final EntityType entityType;
  final int messageId;
  final String nameReaction;

  ToggleReaction({
    required this.chatId,
    required this.entityId,
    required this.entityType,
    required this.messageId,
    required this.nameReaction,
  });
}

class UpdateReactionFromWs extends MessageEvent {
  final int chatId;
  final int messageId;
  final String nameReaction;
  final int amount;
  final bool hasUserReaction;
  final int? userId;

  UpdateReactionFromWs({
    required this.chatId,
    required this.messageId,
    required this.nameReaction,
    required this.amount,
    required this.hasUserReaction,
    this.userId,
  });
}
