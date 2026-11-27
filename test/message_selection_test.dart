import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/history_action.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/responses/message_response.dart';
import 'package:disalive/domain/repositories/chat_repository.dart';
import 'package:disalive/domain/repositories/message_repository.dart';
import 'package:disalive/domain/repositories/reactions_repository.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/features/message/bloc/message_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _Messages implements MessageRepository {
  MessagesResponse? cached;
  final deletedIds = <int>[];

  @override
  Future<Either<Failure, bool>> delete(
    int chatId,
    int entityId,
    EntityType entityType,
    int messageId,
  ) async {
    deletedIds.add(messageId);
    return const Right(true);
  }

  @override
  Future<Either<Failure, MessagesResponse>> get(
    int chatId,
    int entityId,
    EntityType entityType,
    int limit,
    int lastIdMessage,
    int? aroundId,
    int? newerThanId,
    String? searchQuery,
  ) async => Right(
    MessagesResponse(
      messages: lastIdMessage == 0
          ? [
              Message(id: 4, chatId: chatId, userId: 1),
              Message(id: 3, chatId: chatId, userId: 1),
            ]
          : [
              Message(id: 2, chatId: chatId, userId: 1),
              Message(id: 1, chatId: chatId, userId: 1),
            ],
      actions: const [],
    ),
  );

  @override
  MessagesResponse? getCached(int chatId) => cached;

  @override
  void cacheMessages(int chatId, List<Message> messages) =>
      cached = MessagesResponse(
        messages: messages,
        actions: cached?.actions ?? const [],
      );

  @override
  void cacheActions(int chatId, List<HistoryAction> actions) =>
      cached = MessagesResponse(
        messages: cached?.messages ?? const [],
        actions: actions,
      );

  @override
  void clearAllCache() => cached = null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Reactions implements ReactionsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Chats implements ChatRepository {
  @override
  bool isCurrentChat(int chatId) => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'selection spans loaded pages and can be reversed and cleared',
    () async {
      final bus = WsEventBus();
      final bloc = MessageBloc(_Messages(), _Reactions(), _Chats(), bus);
      addTearDown(() async {
        await bloc.close();
        bus.dispose();
      });

      bloc.add(
        GetMessages(
          chatId: 1,
          entityId: 1,
          entityType: EntityType.chat,
          lastIdMessage: 0,
          limit: 2,
        ),
      );
      await bloc.stream.firstWhere((state) => state is MessageLoaded);

      bloc.add(StartMessageSelection(1, 4));
      await bloc.stream.firstWhere(
        (state) =>
            state is MessageLoaded && state.selectedMessageIds.contains(4),
      );
      bloc.add(SelectAllLoadedMessages(1));
      await bloc.stream.firstWhere(
        (state) =>
            state is MessageLoaded && state.selectedMessageIds.length == 2,
      );

      bloc.add(
        GetMessages(
          chatId: 1,
          entityId: 1,
          entityType: EntityType.chat,
          lastIdMessage: 3,
          limit: 2,
        ),
      );
      await bloc.stream.firstWhere(
        (state) =>
            state is MessageLoaded &&
            state.messages.length == 4 &&
            !state.isLoadingMore,
      );
      expect((bloc.state as MessageLoaded).selectedMessageIds, {4, 3});

      bloc.add(SelectAllLoadedMessages(1));
      await bloc.stream.firstWhere(
        (state) =>
            state is MessageLoaded && state.selectedMessageIds.length == 4,
      );
      bloc.add(SetMessageSelected(1, 3, false));
      await bloc.stream.firstWhere(
        (state) =>
            state is MessageLoaded && !state.selectedMessageIds.contains(3),
      );
      expect((bloc.state as MessageLoaded).selectedMessageIds, {4, 2, 1});

      bloc.add(StopMessageSelection(1));
      await bloc.stream.firstWhere(
        (state) => state is MessageLoaded && !state.isSelecting,
      );
      expect((bloc.state as MessageLoaded).selectedMessageIds, isEmpty);
    },
  );

  test(
    'batch deletion removes selected messages through the repository',
    () async {
      final repository = _Messages();
      final bus = WsEventBus();
      final bloc = MessageBloc(repository, _Reactions(), _Chats(), bus);
      addTearDown(() async {
        await bloc.close();
        bus.dispose();
      });
      bloc.add(
        GetMessages(
          chatId: 1,
          entityId: 1,
          entityType: EntityType.chat,
          lastIdMessage: 0,
          limit: 2,
        ),
      );
      await bloc.stream.firstWhere((state) => state is MessageLoaded);
      bloc.add(StartMessageSelection(1, 4));
      await bloc.stream.firstWhere(
        (state) =>
            state is MessageLoaded && state.selectedMessageIds.contains(4),
      );
      bloc.add(SelectAllLoadedMessages(1));
      await bloc.stream.firstWhere(
        (state) =>
            state is MessageLoaded && state.selectedMessageIds.length == 2,
      );
      bloc.add(
        DeleteSelectedMessages(
          chatId: 1,
          entityId: 1,
          entityType: EntityType.chat,
          currentUserId: 1,
          canManageMessages: false,
        ),
      );
      await bloc.stream.firstWhere(
        (state) =>
            state is MessageLoaded &&
            state.messages.isEmpty &&
            !state.isSelecting,
      );
      expect(repository.deletedIds.toSet(), {4, 3});
    },
  );
}
