part of 'connections_bloc.dart';

abstract class ConnectionsEvent extends Equatable {
  const ConnectionsEvent();

  @override
  List<Object?> get props => [];
}

class LoadConnections extends ConnectionsEvent {
  const LoadConnections({
    this.userId,
    this.forceRefresh = false,
    this.silent = false,
  });

  final int? userId;
  final bool forceRefresh;
  final bool silent;

  @override
  List<Object?> get props => [userId, forceRefresh, silent];
}

class StartConnectionOAuth extends ConnectionsEvent {
  const StartConnectionOAuth(this.platform);

  final String platform;

  @override
  List<Object?> get props => [platform];
}

class ConnectionOAuthCompleted extends ConnectionsEvent {
  const ConnectionOAuthCompleted({
    required this.status,
    this.platform,
    this.message,
  });

  final String status;
  final String? platform;
  final String? message;

  bool get isSuccess => status.toLowerCase() == 'ok';

  @override
  List<Object?> get props => [status, platform, message];
}

class ToggleConnectionVisibility extends ConnectionsEvent {
  const ToggleConnectionVisibility({
    required this.id,
    required this.showOnProfile,
  });

  final int id;
  final bool showOnProfile;

  @override
  List<Object?> get props => [id, showOnProfile];
}

class DeleteConnection extends ConnectionsEvent {
  const DeleteConnection(this.id);

  final int id;

  @override
  List<Object?> get props => [id];
}
