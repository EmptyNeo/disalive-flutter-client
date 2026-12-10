import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class BotCommand extends Equatable {
  const BotCommand({required this.command, required this.description});

  final String command;
  final String description;

  factory BotCommand.fromMap(Map<String, dynamic> map) {
    final rawCommand = (map['command'] ?? '').toString().trim();
    return BotCommand(
      command: rawCommand.startsWith('/') ? rawCommand.substring(1) : rawCommand,
      description: (map['description'] ?? '').toString().trim(),
    );
  }

  @override
  List<Object?> get props => [command, description];
}

class BotChatCommandsInfo extends Equatable {
  const BotChatCommandsInfo({
    this.commands = const [],
    this.isBotChat = false,
  });

  final List<BotCommand> commands;
  final bool isBotChat;

  factory BotChatCommandsInfo.fromMap(Map<String, dynamic> map) {
    final rawCommands = map['commands'];
    final commands = rawCommands is List
        ? rawCommands
              .whereType<Map>()
              .map((item) => BotCommand.fromMap(Map<String, dynamic>.from(item)))
              .where((item) => item.command.isNotEmpty)
              .toList()
        : const <BotCommand>[];
    return BotChatCommandsInfo(
      commands: commands,
      isBotChat: DataParser.parseBool(map['isBotChat']) ?? false,
    );
  }

  @override
  List<Object?> get props => [commands, isBotChat];
}
