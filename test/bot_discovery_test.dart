import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:disalive/data/repositories/bot_repository_impl.dart';
import 'package:disalive/domain/enums/bot_category.dart';
import 'package:disalive/domain/enums/user_status.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/bot_chat_commands.dart';
import 'package:disalive/domain/models/bot_install_targets.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/discover_bot.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/repositories/bot_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/presentation/features/bots/add_bot_to_server_screen.dart';
import 'package:disalive/presentation/features/bots/bloc/bot_discovery_bloc.dart';
import 'package:disalive/presentation/features/bots/bloc/bot_install_bloc.dart';
import 'package:disalive/presentation/features/bots/bot_discovery_sidebar.dart';
import 'package:disalive/presentation/features/message/widgets/message_link_text.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeStorage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'test-session';
}

class _FakeBotRepository implements BotRepository {
  List<DiscoverBot> discoverResult = const [];
  BotInstallTargets targetsResult = const BotInstallTargets(
    botId: 0,
    servers: [],
  );
  Chat? openChatResult;
  final List<({String? query, BotCategory? category})> discoverCalls = [];
  final List<({int botId, int serverId})> installCalls = [];
  final List<int?> openChatBotIds = [];

  @override
  Future<Either<Failure, List<DiscoverBot>>> discover({
    String? query,
    BotCategory? category,
  }) async {
    discoverCalls.add((query: query, category: category));
    return Right(discoverResult);
  }

  @override
  Future<Either<Failure, BotInstallTargets>> getInstallTargets(
    String username,
  ) async {
    return Right(targetsResult);
  }

  @override
  Future<Either<Failure, bool>> installBot({
    required int botId,
    required int serverId,
  }) async {
    installCalls.add((botId: botId, serverId: serverId));
    return const Right(true);
  }

  @override
  Future<Either<Failure, bool>> uninstallBot({
    required int botId,
    required int serverId,
  }) async {
    return const Right(true);
  }

  @override
  Future<Either<Failure, Chat>> openChat({
    int? botId,
    int? botUserId,
    String? username,
    String? fallbackName,
    UserModel? fallbackUser,
  }) async {
    openChatBotIds.add(botId);
    return Right(
      openChatResult ??
          Chat(id: 99, name: fallbackName ?? 'Bot', user: fallbackUser),
    );
  }

  @override
  Future<Either<Failure, BotChatCommandsInfo>> getMyCommands(
    int chatId, {
    bool forceRefresh = false,
  }) async => const Right(BotChatCommandsInfo());
}

void main() {
  group('BotRepositoryImpl', () {
    test('discover, installTargets, install and openChat match API contract', () async {
      final recorded = <({String path, Map<String, String> body})>[];
      final client = MockClient((request) async {
        recorded.add((path: request.url.path, body: request.bodyFields));
        if (request.url.path.endsWith('bots/discover.php')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'bots': [
                  {
                    'id': 7,
                    'userId': 70,
                    'username': 'tee7',
                    'name': 'TEE7',
                    'bannerColor': '#1976D2',
                    'status': 'online',
                    'description': 'Автор: https://disalive.ru/docs',
                    'category': 'MODERATION',
                    'serverCount': 12,
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path.endsWith('bots/manage.php') &&
            request.bodyFields['action'] == 'installTargets') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'botId': 7,
                'servers': [
                  {'id': 1, 'name': 'Alpha', 'installed': 1},
                  {'id': 2, 'name': 'Beta', 'installed': 0},
                ],
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('bots/manage.php') &&
            request.bodyFields['action'] == 'install') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'botId': 7, 'serverId': 2},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('bots/openChat.php')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'chatId': 555},
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final repo = BotRepositoryImpl(
        HttpClientService(client: client, secureStorage: _FakeStorage()),
      );

      final discovered = await repo.discover(
        query: 'tee',
        category: BotCategory.moderation,
      );
      expect(discovered.isRight(), isTrue);
      final bots = discovered.getOrElse(() => const []);
      expect(bots, hasLength(1));
      expect(bots.first.username, 'tee7');
      expect(bots.first.category, BotCategory.moderation);
      expect(bots.first.isOnline, isTrue);
      expect(bots.first.serverCount, 12);
      expect(recorded[0].body['query'], 'tee');
      expect(recorded[0].body['category'], 'MODERATION');

      final targets = await repo.getInstallTargets('@tee7');
      expect(targets.isRight(), isTrue);
      final targetData = targets.getOrElse(
        () => const BotInstallTargets(botId: 0, servers: []),
      );
      expect(targetData.botId, 7);
      expect(targetData.servers.map((s) => s.installed).toList(), [
        true,
        false,
      ]);
      expect(recorded[1].body['username'], 'tee7');

      final installed = await repo.installBot(botId: 7, serverId: 2);
      expect(installed, const Right<Failure, bool>(true));
      expect(recorded[2].body['action'], 'install');
      expect(recorded[2].body['botId'], '7');
      expect(recorded[2].body['serverId'], '2');

      final chat = await repo.openChat(
        botId: 7,
        botUserId: 70,
        username: 'tee7',
        fallbackName: 'TEE7',
      );
      expect(chat.isRight(), isTrue);
      expect(chat.getOrElse(() => const Chat(id: 0, name: '')).id, 555);
      expect(recorded[3].body['botId'], '7');
      expect(recorded[3].body['botUserId'], '70');
      expect(recorded[3].body['username'], 'tee7');
    });
  });

  group('BotDiscoverySidebar', () {
    testWidgets('renders bot cards on narrow screen and triggers actions', (
      tester,
    ) async {
      final repo = _FakeBotRepository()
        ..discoverResult = const [
          DiscoverBot(
            id: 1,
            userId: 10,
            username: 'tee7',
            name: 'TEE7',
            bannerColor: '#1976D2',
            status: UserStatus.online,
            description: 'Модерирует серверы https://disalive.ru',
            category: BotCategory.moderation,
            serverCount: 12,
          ),
        ];
      final bloc = BotDiscoveryBloc(repo)..add(const LoadDiscoverBots());
      addTearDown(bloc.close);

      DiscoverBot? profileOpened;
      DiscoverBot? addOpened;
      Chat? chatOpened;

      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 288,
              height: 700,
              child: BotDiscoverySidebar(
                gridView: false,
                bloc: bloc,
                onOpenProfile: (bot) => profileOpened = bot,
                onAddBot: (bot) => addOpened = bot,
                onOpenChat: (chat) => chatOpened = chat,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TEE7'), findsOneWidget);
      expect(find.text('@tee7'), findsOneWidget);
      expect(find.text('12 серверов'), findsOneWidget);
      expect(find.byType(MessageLinkText), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('public_bot_profile_1')));
      await tester.pump();
      expect(profileOpened?.username, 'tee7');

      await tester.tap(find.byKey(const ValueKey('public_bot_add_1')));
      await tester.pump();
      expect(addOpened?.username, 'tee7');

      await tester.tap(find.byKey(const ValueKey('public_bot_message_1')));
      await tester.pumpAndSettle();
      expect(repo.openChatBotIds, [1]);
      expect(chatOpened?.id, 99);

      await tester.tap(find.byKey(const ValueKey('bot_category_GAMES')));
      await tester.pumpAndSettle();
      expect(repo.discoverCalls.last.category, BotCategory.games);
    });
  });

  group('AddBotToServerScreen', () {
    testWidgets('selects available server and submits install', (tester) async {
      final repo = _FakeBotRepository()
        ..targetsResult = const BotInstallTargets(
          botId: 7,
          servers: [
            BotInstallTargetServer(id: 1, name: 'Already Here', installed: true),
            BotInstallTargetServer(id: 2, name: 'My Gaming Hub', installed: false),
          ],
        );
      final bloc = BotInstallBloc(repo)
        ..add(const LoadBotInstallTargets('tee7'));
      addTearDown(bloc.close);

      await tester.pumpWidget(
        CupertinoApp(
          home: BlocProvider.value(
            value: bloc,
            child: const AddBotToServerScreen(
              botUsername: 'tee7',
              botName: 'TEE7',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Already Here'), findsOneWidget);
      expect(find.text('Добавлен'), findsOneWidget);
      expect(find.text('My Gaming Hub'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('bot_install_server_2')));
      await tester.pump();

      await tester.tap(find.text('Добавить на сервер'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));

      expect(repo.installCalls, [(botId: 7, serverId: 2)]);
    });
  });
}
