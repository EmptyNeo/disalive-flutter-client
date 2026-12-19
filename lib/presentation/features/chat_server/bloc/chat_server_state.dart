// lib/presentation/features/chat_server/bloc/chat_server_state.dart
part of 'chat_server_bloc.dart';

@immutable
abstract class ChatServerState {}

class ChatServerInitial extends ChatServerState {}

class ChatServerConnecting extends ChatServerState {}

class ChatServerConnected extends ChatServerState {
  final int resyncNonce;

  ChatServerConnected({this.resyncNonce = 0});
}

class ChatServerDisconnected extends ChatServerState {}

class ChatServerFailure extends ChatServerState {
  final String error;

  ChatServerFailure(this.error);
}
