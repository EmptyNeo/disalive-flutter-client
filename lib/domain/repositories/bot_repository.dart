import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/bot_category.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/bot_chat_commands.dart';
import 'package:disalive/domain/models/bot_install_targets.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/discover_bot.dart';
import 'package:disalive/domain/models/user.dart';

abstract class BotRepository {
  Future<Either<Failure, List<DiscoverBot>>> discover({
    String? query,
    BotCategory? category,
  });

  Future<Either<Failure, BotInstallTargets>> getInstallTargets(String username);

  Future<Either<Failure, bool>> installBot({
    required int botId,
    required int serverId,
  });

  Future<Either<Failure, bool>> uninstallBot({
    required int botId,
    required int serverId,
  });

  Future<Either<Failure, Chat>> openChat({
    int? botId,
    int? botUserId,
    String? username,
    String? fallbackName,
    UserModel? fallbackUser,
  });

  Future<Either<Failure, BotChatCommandsInfo>> getMyCommands(
    int chatId, {
    bool forceRefresh = false,
  });
}
