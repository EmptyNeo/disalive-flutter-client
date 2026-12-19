// lib/presentation/features/chat_server/bloc/chat_server_event.dart
part of 'chat_server_bloc.dart';

@immutable
abstract class ChatServerEvent {}

class ConnectToChatServer extends ChatServerEvent {}

class DisconnectFromChatServer extends ChatServerEvent {
  final bool clearCursor;

  DisconnectFromChatServer({this.clearCursor = false});
}

class SendChatServerMessage extends ChatServerEvent {
  final Map<String, dynamic> data;

  SendChatServerMessage(this.data);
}

class SetConnection extends ChatServerEvent {}

class SetDisconnection extends ChatServerEvent {}

class SetConnected extends ChatServerEvent {}

class TriggerChatServerResync extends ChatServerEvent {}
