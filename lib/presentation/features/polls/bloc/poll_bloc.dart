import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/message_additional_data.dart';
import 'package:disalive/domain/models/poll.dart';
import 'package:disalive/domain/repositories/poll_repository.dart';
import 'package:disalive/domain/repositories/message_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
part 'poll_event.dart';
part 'poll_state.dart';

class PollBloc extends Bloc<PollEvent, PollState> {
  PollBloc(this.repository, this.messages, this.users, WsEventBus bus)
    : super(PollState()) {
    on<PollReceived>((event, emit) => _apply(event.data, emit));
    on<PollRequested>(_request);
    on<PollCreated>(_create);
    subscription = bus.subscribe(
      table: 'Poll',
      action: ActionType.update,
      onData: (event) => add(PollReceived(event.data)),
    );
  }
  final PollRepository repository;
  final MessageRepository messages;
  final UserRepository users;
  late final StreamSubscription subscription;
  final Set<int> _busy = {};
  void _apply(Map<String, dynamic> data, Emitter<PollState> emit) {
    final id = int.tryParse('${data['messageId']}');
    final chat = int.tryParse('${data['chatId']}');
    if (id == null || chat == null || data['poll'] is! Map) return;
    var next = Poll(raw: Map<String, dynamic>.from(data['poll'] as Map));
    final cached = messages
        .getCached(chat)
        ?.messages
        .where((m) => m.id == id)
        .firstOrNull
        ?.additionalData
        ?.poll;
    final stored = state.polls[id];
    final old =
        stored != null && (cached == null || stored.version >= cached.version)
        ? stored
        : cached;
    if (old != null && old.version > next.version) {
      if (old.myVotes != null || next.myVotes == null) return;
      next = old.withVotes(next.myVotes);
    } else {
      final mine = '${data['voterUserId']}' == '${users.getCurrentUser()?.id}';
      next = next.withVotes(
        next.myVotes ??
            (mine && data['selectedAnswers'] is List
                ? (data['selectedAnswers'] as List).map((e) => '$e').toList()
                : old?.myVotes),
      );
    }
    final polls = {...state.polls, id: next};
    if (polls.length > 200) polls.remove(polls.keys.first);
    final page = messages.getCached(chat);
    if (page != null) {
      messages.cacheMessages(chat, [
        for (final m in page.messages)
          m.id == id
              ? m.copyWith(
                  additionalData: MessageAdditionalData.parse({
                    ...?m.additionalData?.raw,
                    'poll': next.raw,
                  }),
                )
              : m,
      ]);
    }
    emit(state.copyWith(polls: polls));
  }

  Future<void> _request(PollRequested event, Emitter<PollState> emit) async {
    if (!_busy.add(event.messageId)) return;
    emit(
      state.copyWith(
        busy: {...state.busy, event.messageId},
        errors: {...state.errors}..remove(event.messageId),
      ),
    );
    try {
      final poll =
          state.polls[event.messageId] ??
          messages
              .getCached(event.chatId)
              ?.messages
              .where((m) => m.id == event.messageId)
              .firstOrNull
              ?.additionalData
              ?.poll;
      final optionIds = {
        for (final option
            in (poll?.raw['options'] as List? ?? const []).whereType<Map>())
          '${option['id']}': option['id'],
      };
      final result = await repository.update(
        event.chatId,
        event.messageId,
        event.entity,
        event.action,
        [
          for (final answer in event.answers)
            (optionIds[answer] ?? answer) as Object,
        ],
      );
      result.fold(
        (failure) => emit(
          state.copyWith(
            errors: {...state.errors, event.messageId: failure.message},
          ),
        ),
        (data) => _apply(data, emit),
      );
    } catch (_) {
      emit(
        state.copyWith(
          errors: {
            ...state.errors,
            event.messageId: 'Не удалось обновить опрос',
          },
        ),
      );
    } finally {
      _busy.remove(event.messageId);
      emit(state.copyWith(busy: {...state.busy}..remove(event.messageId)));
    }
  }

  Future<void> _create(PollCreated event, Emitter<PollState> emit) async {
    if (state.creating) return;
    emit(state.copyWith(creating: true, clearCreate: true));
    try {
      final result = await repository.create(
        event.chatId,
        event.entity,
        event.poll,
      );
      result.fold(
        (failure) =>
            emit(state.copyWith(creating: false, createError: failure.message)),
        (message) => emit(
          state.copyWith(
            creating: false,
            created: message.copyWith(user: users.getCurrentUser()),
          ),
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          creating: false,
          createError: 'Не удалось создать опрос',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await subscription.cancel();
    return super.close();
  }
}
