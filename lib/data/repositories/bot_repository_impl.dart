import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/enums/bot_category.dart';
import 'package:disalive/domain/enums/chat_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/bot_chat_commands.dart';
import 'package:disalive/domain/models/bot_install_targets.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/discover_bot.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/repositories/bot_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/presentation/utils/data_parser.dart';

class BotRepositoryImpl implements BotRepository {
  BotRepositoryImpl(this._httpClient);

  final HttpClientService _httpClient;
  final Map<int, ({BotChatCommandsInfo info, DateTime fetchedAt})>
  _commandsCache = {};
  static const Duration _commandsCacheTtl = Duration(seconds: 30);

  @override
  Future<Either<Failure, List<DiscoverBot>>> discover({
    String? query,
    BotCategory? category,
  }) {
    final trimmedQuery = query?.trim();
    return _httpClient.postFormData<List<DiscoverBot>>(
      endpoint: 'bots/discover.php',
      data: {
        if (trimmedQuery != null && trimmedQuery.isNotEmpty)
          'query': trimmedQuery,
        if (category != null) 'category': category.value,
      },
      apiType: ApiType.v1,
      requireAuth: true,
      fromJson: (json) {
        if (json is! Map) {
          throw const FormatException('Invalid bots discover response');
        }
        final rawBots = json['bots'];
        if (rawBots is! List) return const [];
        return rawBots
            .whereType<Map>()
            .map((item) => DiscoverBot.fromMap(Map<String, dynamic>.from(item)))
            .toList();
      },
    );
  }

  @override
  Future<Either<Failure, BotInstallTargets>> getInstallTargets(
    String username,
  ) {
    final cleanUsername = username.trim().replaceFirst(RegExp(r'^@+'), '');
    return _httpClient.postFormData<BotInstallTargets>(
      endpoint: 'bots/manage.php',
      data: {'action': 'installTargets', 'username': cleanUsername},
      apiType: ApiType.v1,
      requireAuth: true,
      fromJson: (json) {
        if (json is! Map) {
          throw const FormatException('Invalid bot installTargets response');
        }
        return BotInstallTargets.fromMap(Map<String, dynamic>.from(json));
      },
    );
  }

  @override
  Future<Either<Failure, bool>> installBot({
    required int botId,
    required int serverId,
  }) {
    return _httpClient.postFormData<bool>(
      endpoint: 'bots/manage.php',
      data: {'action': 'install', 'botId': botId, 'serverId': serverId},
      apiType: ApiType.v1,
      requireAuth: true,
      fromJson: (_) => true,
    );
  }

  @override
  Future<Either<Failure, bool>> uninstallBot({
    required int botId,
    required int serverId,
  }) {
    return _httpClient.postFormData<bool>(
      endpoint: 'bots/manage.php',
      data: {'action': 'uninstall', 'botId': botId, 'serverId': serverId},
      apiType: ApiType.v1,
      requireAuth: true,
      fromJson: (_) => true,
    );
  }

  @override
  Future<Either<Failure, Chat>> openChat({
    int? botId,
    int? botUserId,
    String? username,
    String? fallbackName,
    UserModel? fallbackUser,
  }) {
    final cleanUsername = username?.trim().replaceFirst(RegExp(r'^@+'), '');
    return _httpClient.postFormData<Chat>(
      endpoint: 'bots/openChat.php',
      data: {
        if (botId != null && botId > 0) 'botId': botId,
        if (botUserId != null && botUserId > 0) 'botUserId': botUserId,
        if (cleanUsername != null && cleanUsername.isNotEmpty)
          'username': cleanUsername,
      },
      apiType: ApiType.v1,
      requireAuth: true,
      fromJson: (json) {
        if (json is! Map) {
          throw const FormatException('Invalid bot openChat response');
        }
        final map = Map<String, dynamic>.from(json);
        final nestedChat = map['chat'];
        if (nestedChat is Map) {
          final chatMap = Map<String, dynamic>.from(nestedChat);
          final chatId = DataParser.parseInt(
            chatMap['chatId'] ?? chatMap['id'],
          );
          if (chatId != null && chatId > 0) {
            chatMap['chatId'] = chatId;
            return _mergeFallback(
              Chat.fromMap(chatMap),
              fallbackName: fallbackName,
              fallbackUser: fallbackUser,
            );
          }
        }
        final chatId = DataParser.parseInt(map['chatId'] ?? map['id']);
        if (chatId == null || chatId <= 0) {
          throw const FormatException('Missing chatId in bot openChat');
        }
        if (map.containsKey('name') || map.containsKey('user')) {
          map['chatId'] = chatId;
          return _mergeFallback(
            Chat.fromMap(map),
            fallbackName: fallbackName,
            fallbackUser: fallbackUser,
          );
        }
        return Chat(
          id: chatId,
          name: fallbackName ?? fallbackUser?.getDisplayName ?? 'Бот',
          type: ChatType.personal,
          isPersonal: true,
          user: fallbackUser,
        );
      },
    );
  }

  @override
  Future<Either<Failure, BotChatCommandsInfo>> getMyCommands(
    int chatId, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = _commandsCache[chatId];
      if (cached != null &&
          DateTime.now().difference(cached.fetchedAt) < _commandsCacheTtl) {
        return Right(cached.info);
      }
    }

    final result = await _httpClient.postFormData<BotChatCommandsInfo>(
      endpoint: 'bots/getMyCommands.php',
      data: {'chatId': chatId},
      apiType: ApiType.v1,
      requireAuth: true,
      fromJson: (json) {
        if (json is! Map) {
          return const BotChatCommandsInfo();
        }
        return BotChatCommandsInfo.fromMap(Map<String, dynamic>.from(json));
      },
    );

    result.fold((_) => null, (info) {
      _commandsCache[chatId] = (info: info, fetchedAt: DateTime.now());
    });
    return result;
  }

  Chat _mergeFallback(
    Chat chat, {
    String? fallbackName,
    UserModel? fallbackUser,
  }) {
    final needsName = chat.name.trim().isEmpty && fallbackName != null;
    final needsUser = chat.user == null && fallbackUser != null;
    final needsType = chat.type == null;
    if (!needsName && !needsUser && !needsType) return chat;
    return chat.copyWith(
      name: needsName ? fallbackName : null,
      user: needsUser ? fallbackUser : null,
      type: needsType ? ChatType.personal : null,
      isPersonal: chat.isPersonal ?? true,
    );
  }
}
