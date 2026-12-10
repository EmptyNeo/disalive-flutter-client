part of 'bot_install_bloc.dart';

abstract class BotInstallEvent extends Equatable {
  const BotInstallEvent();

  @override
  List<Object?> get props => [];
}

class LoadBotInstallTargets extends BotInstallEvent {
  final String username;

  const LoadBotInstallTargets(this.username);

  @override
  List<Object?> get props => [username];
}

class SearchBotInstallServers extends BotInstallEvent {
  final String query;

  const SearchBotInstallServers(this.query);

  @override
  List<Object?> get props => [query];
}

class ToggleBotInstallServer extends BotInstallEvent {
  final int serverId;

  const ToggleBotInstallServer(this.serverId);

  @override
  List<Object?> get props => [serverId];
}

class SubmitBotInstall extends BotInstallEvent {
  const SubmitBotInstall();
}

class ClearBotInstallError extends BotInstallEvent {
  const ClearBotInstallError();
}
