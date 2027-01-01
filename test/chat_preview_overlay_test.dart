import 'package:dartz/dartz.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/domain/enums/chat_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/responses/message_response.dart';
import 'package:disalive/domain/models/ui/action_item.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/repositories/members_repository.dart';
import 'package:disalive/domain/repositories/message_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/presentation/features/chat/widgets/chat_preview_overlay.dart';
import 'package:disalive/presentation/features/message/widgets/new_messages_separator.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMessageRepository implements MessageRepository {
  final List<Message> messages;
  int getCalls = 0;

  _FakeMessageRepository(this.messages);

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
  ) async {
    getCalls++;
    if (lastIdMessage > 0) {
      return const Right(MessagesResponse(messages: [], actions: []));
    }
    return Right(MessagesResponse(messages: messages, actions: const []));
  }

  @override
  MessagesResponse? getCached(int chatId) => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SpyMembersRepository implements MembersRepository {
  int updateCalls = 0;

  @override
  Future<Either<Failure, bool>> update({
    required int entityId,
    required EntityType entityType,
    int? chatId,
    bool? toggleMuted,
    bool? toggleFixed,
    int? lastIdReadMessage,
    int? orderFixed,
  }) async {
    updateCalls++;
    return const Right(true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUserRepository implements UserRepository {
  final UserModel currentUser;

  _FakeUserRepository(this.currentUser);

  @override
  UserModel? getCurrentUser() => currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'ChatPreviewOverlay shows unread messages without marking them read and runs actions',
    (tester) async {
      await sl.reset();

      final messageRepo = _FakeMessageRepository([
        Message(
          id: 102,
          chatId: 5,
          userId: 2,
          text: 'Новое сообщение, которое не должно прочитаться',
          time: '2027-01-01 16:10:00',
          user: const UserModel(id: 2, displayName: 'Никита', username: 'nikita'),
        ),
        Message(
          id: 101,
          chatId: 5,
          userId: 2,
          text: 'Старое прочитанное сообщение',
          time: '2027-01-01 16:00:00',
          user: const UserModel(id: 2, displayName: 'Никита', username: 'nikita'),
        ),
      ]);
      final membersRepo = _SpyMembersRepository();
      final userRepo = _FakeUserRepository(
        const UserModel(id: 1, displayName: 'Я', username: 'me'),
      );

      sl.registerSingleton<MessageRepository>(messageRepo);
      sl.registerSingleton<MembersRepository>(membersRepo);
      sl.registerSingleton<UserRepository>(userRepo);

      var openedChat = false;
      var pinnedTapped = false;

      final chat = Chat(
        id: 5,
        name: 'Никита',
        type: ChatType.personal,
        newMessagesCount: 1,
        member: const Member(id: 10, fkUser: 1, lastIdReadMessage: 101),
        user: const UserModel(id: 2, displayName: 'Никита', username: 'nikita'),
      );

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: Builder(
              builder: (context) => Center(
                child: CupertinoButton(
                  onPressed: () {
                    ChatPreviewOverlay.showForChat(
                      context,
                      chat: chat,
                      actions: [
                        ActionItem(
                          icon: CupertinoIcons.pin_fill,
                          label: 'Закрепить',
                          onTap: () => pinnedTapped = true,
                        ),
                      ],
                      onOpenChat: () => openedChat = true,
                    );
                  },
                  child: const Text('Предпросмотр'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Предпросмотр'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('chat_preview_card')), findsOneWidget);
      expect(
        find.textContaining(
          'Новое сообщение, которое не должно прочитаться',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Старое прочитанное сообщение', findRichText: true),
        findsOneWidget,
      );
      expect(find.byType(NewMessagesSeparator), findsOneWidget);
      expect(messageRepo.getCalls, 1);
      // Критично: предпросмотр никогда не помечает сообщения прочитанными!
      expect(membersRepo.updateCalls, 0);

      // Нажатие на фон закрывает оверлей без прочтения.
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chat_preview_card')), findsNothing);
      expect(membersRepo.updateCalls, 0);
      expect(openedChat, isFalse);

      // Открываем снова и проверяем действие «Закрепить».
      await tester.tap(find.text('Предпросмотр'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Закрепить'));
      await tester.pumpAndSettle();
      expect(pinnedTapped, isTrue);
      expect(find.byKey(const ValueKey('chat_preview_card')), findsNothing);
      expect(membersRepo.updateCalls, 0);

      // Открываем снова и проверяем «Открыть чат».
      await tester.tap(find.text('Предпросмотр'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Открыть чат'));
      await tester.pumpAndSettle();
      expect(openedChat, isTrue);
      expect(find.byKey(const ValueKey('chat_preview_card')), findsNothing);
    },
  );
}
