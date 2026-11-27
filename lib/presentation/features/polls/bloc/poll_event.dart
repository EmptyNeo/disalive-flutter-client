part of 'poll_bloc.dart';

abstract class PollEvent {}

class PollReceived extends PollEvent {
  PollReceived(this.data);
  final Map<String, dynamic> data;
}

class PollRequested extends PollEvent {
  PollRequested(
    this.chatId,
    this.messageId,
    this.entity, {
    this.action = 'get',
    this.answers = const [],
  });
  final int chatId, messageId;
  final EntityKey entity;
  final String action;
  final List<String> answers;
}

class PollCreated extends PollEvent {
  PollCreated(this.chatId, this.entity, this.poll);
  final int chatId;
  final EntityKey entity;
  final Map<String, dynamic> poll;
}
