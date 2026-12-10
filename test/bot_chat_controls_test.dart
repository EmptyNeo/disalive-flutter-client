import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:disalive/data/repositories/bot_repository_impl.dart';
import 'package:disalive/domain/enums/bot_category.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/bot_chat_commands.dart';
import 'package:disalive/domain/models/bot_install_targets.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/discover_bot.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/message_additional_data.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/repositories/bot_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/presentation/features/bots/bloc/bot_chat_bloc.dart';
import 'package:disalive/presentation/features/chat/widgets/bot_commands_popover.dart';
import 'package:disalive/presentation/features/chat/widgets/bot_reply_keyboard.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeStorage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'test-session';
}

class _FakeBotRepository implements BotRepository {
  BotChatCommandsInfo commandsInfo = const BotChatCommandsInfo();
  int getCommandsCalls = 0;

  @override
  Future<Either<Failure, BotChatCommandsInfo>> getMyCommands(
    int chatId, {
    bool forceRefresh = false,
  }) async {
    getCommandsCalls++;
    return Right(commandsInfo);
  }

  @override
  Future<Either<Failure, List<DiscoverBot>>> discover({
    String? query,
    BotCategory? category,
  }) async => const Right([]);

  @override
  Future<Either<Failure, BotInstallTargets>> getInstallTargets(
    String username,
  ) async => const Right(BotInstallTargets(botId: 0, servers: []));

  @override
  Future<Either<Failure, bool>> installBot({
    required int botId,
    required int serverId,
  }) async => const Right(true);

  @override
  Future<Either<Failure, bool>> uninstallBot({
    required int botId,
    required int serverId,
  }) async => const Right(true);

  @override
  Future<Either<Failure, Chat>> openChat({
    int? botId,
    int? botUserId,
    String? username,
    String? fallbackName,
    UserModel? fallbackUser,
  }) async => const Right(Chat(id: 1, name: 'Bot'));
}

void main() {
  group('BotReplyKeyboardData.parse', () {
    test('normalizes string and object buttons, oneTime and placeholder', () {
      final parsed = BotReplyKeyboardData.parse({
        'keyboard': [
          ['  Начать  ', {'text': 'Помощь'}, '   '],
          [{'text': 'Настройки'}],
        ],
        'oneTime': true,
        'placeholder': 'Выберите действие...',
      });
      expect(parsed, isNotNull);
      expect(parsed!.hasButtons, isTrue);
      expect(parsed.oneTime, isTrue);
      expect(parsed.placeholder, 'Выберите действие...');
      expect(parsed.rows.length, 2);
      expect(parsed.rows[0].map((b) => b.text).toList(), ['Начать', 'Помощь']);
      expect(parsed.rows[1].map((b) => b.text).toList(), ['Настройки']);
    });

    test('parses remove flag and empty keyboard as remove', () {
      expect(BotReplyKeyboardData.parse({'remove': true})?.remove, isTrue);
      expect(BotReplyKeyboardData.parse({'keyboard': []})?.remove, isTrue);
    });

    test('Message.fromMap reads top-level replyKeyboard fallback', () {
      final msg = Message.fromMap({
        'id': 10,
        'chatId': 1,
        'text': 'Привет',
        'replyKeyboard': {
          'keyboard': [
            ['Да', 'Нет'],
          ],
        },
      });
      expect(msg.additionalData?.replyKeyboard?.hasButtons, isTrue);
      expect(
        msg.additionalData!.replyKeyboard!.rows.first.map((b) => b.text),
        ['Да', 'Нет'],
      );
    });
  });

  group('BotRepositoryImpl.getMyCommands', () {
    test('fetches commands and caches them per chatId', () async {
      var hits = 0;
      final client = MockClient((request) async {
        hits++;
        expect(request.url.path.endsWith('bots/getMyCommands.php'), isTrue);
        expect(request.bodyFields['chatId'], '42');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'isBotChat': true,
              'commands': [
                {'command': 'start', 'description': 'Запустить бота'},
                {'command': '/help', 'description': 'Справка'},
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final repo = BotRepositoryImpl(
        HttpClientService(client: client, secureStorage: _FakeStorage()),
      );

      final first = await repo.getMyCommands(42);
      final second = await repo.getMyCommands(42);
      expect(hits, 1);
      final info = first.getOrElse(() => const BotChatCommandsInfo());
      expect(info.isBotChat, isTrue);
      expect(info.commands.map((c) => c.command).toList(), ['start', 'help']);
      expect(second.isRight(), isTrue);
    });
  });

  group('BotChatBloc', () {
    test('syncs reply keyboard, respects manual hide, remove and start panel', () async {
      final repo = _FakeBotRepository()
        ..commandsInfo = const BotChatCommandsInfo(
          isBotChat: true,
          commands: [BotCommand(command: 'start', description: 'Начать')],
        );
      final bloc = BotChatBloc(repo);
      addTearDown(bloc.close);

      bloc.add(const LoadBotChatCommands(chatId: 5, isPersonalChat: true));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.isBotChat, isTrue);
      expect(bloc.state.commands.length, 1);

      bloc.add(const SyncBotChatMessages([]));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.shouldShowStartPanel, isTrue);

      final msg1 = Message.fromMap({
        'id': 100,
        'chatId': 5,
        'text': 'Меню',
        'additionalData': {
          'replyKeyboard': {
            'keyboard': [
              ['Кнопка 1', 'Кнопка 2'],
            ],
            'oneTime': true,
          },
        },
      });
      bloc.add(SyncBotChatMessages([msg1]));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.shouldShowStartPanel, isFalse);
      expect(bloc.state.hasReplyKeyboard, isTrue);
      expect(bloc.state.isReplyKeyboardVisible, isTrue);

      bloc.add(const HideBotReplyKeyboard());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.isReplyKeyboardVisible, isFalse);

      // Re-syncing same messages must not force-reopen manually hidden keyboard
      bloc.add(SyncBotChatMessages([msg1]));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.isReplyKeyboardVisible, isFalse);

      // Newer message with remove clears replyKeyboard
      final msg2 = Message.fromMap({
        'id': 101,
        'chatId': 5,
        'text': 'Убрали',
        'additionalData': {
          'replyKeyboard': {'remove': true},
        },
      });
      bloc.add(SyncBotChatMessages([msg1, msg2]));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.hasReplyKeyboard, isFalse);
      expect(bloc.state.isReplyKeyboardVisible, isFalse);
    });
  });

  group('Bot widgets', () {
    testWidgets('BotReplyKeyboardView renders rows and fires button text', (
      tester,
    ) async {
      String? tapped;
      const keyboard = BotReplyKeyboardData(
        rows: [
          [BotReplyKeyboardButton(text: 'Да'), BotReplyKeyboardButton(text: 'Нет')],
        ],
      );

      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 300,
              child: BotReplyKeyboardView(
                keyboard: keyboard,
                enabled: true,
                onButtonTap: (text) => tapped = text,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Да'));
      expect(tapped, 'Да');
    });

    testWidgets('BotCommandsPopover renders commands and triggers selection', (
      tester,
    ) async {
      BotCommand? selected;
      const commands = [
        BotCommand(command: 'start', description: 'Начать работу'),
        BotCommand(command: 'help', description: 'Помощь'),
      ];

      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 300,
              child: BotCommandsPopover(
                commands: commands,
                onSelect: (cmd) => selected = cmd,
              ),
            ),
          ),
        ),
      );

      expect(find.text('/start'), findsOneWidget);
      expect(find.text('Помощь'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('bot_command_item_help')));
      expect(selected?.command, 'help');
    });
  });
}
