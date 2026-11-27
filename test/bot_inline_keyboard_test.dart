import 'dart:convert';
import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:disalive/data/repositories/bot_button_repository_impl.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/history_action.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/responses/message_response.dart';
import 'package:disalive/domain/repositories/bot_button_repository.dart';
import 'package:disalive/domain/repositories/chat_repository.dart';
import 'package:disalive/domain/repositories/message_repository.dart';
import 'package:disalive/domain/repositories/reactions_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/features/message/bloc/message_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Storage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'session-key';
}

class _Messages implements MessageRepository {
  MessagesResponse? cached;

  @override
  Future<Either<Failure, MessagesResponse>> get(
    int chatId,
    int entityId,
    EntityType entityType,
    int limit,
    int lastIdMessage,
    int? aroundId,
    int? newerThanId,
    String? searchQuery,
  ) async => const Right(MessagesResponse(messages: [], actions: []));

  @override
  MessagesResponse? getCached(int chatId) => cached;

  @override
  void cacheMessages(int chatId, List<Message> messages) =>
      cached = MessagesResponse(
        messages: messages,
        actions: cached?.actions ?? const [],
      );

  @override
  void cacheActions(int chatId, List<HistoryAction> actions) =>
      cached = MessagesResponse(
        messages: cached?.messages ?? const [],
        actions: actions,
      );

  @override
  void clearAllCache() => cached = null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Reactions implements ReactionsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Chats implements ChatRepository {
  @override
  bool isCurrentChat(int chatId) => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _BotButtons implements BotButtonRepository {
  final completer = Completer<Either<Failure, int>>();
  int calls = 0;

  @override
  Future<Either<Failure, int>> pressButton({
    required int messageId,
    required int row,
    required int button,
  }) {
    calls++;
    return completer.future;
  }
}

void main() {
  test('additionalData preserves button positions and round trips', () {
    final raw = {
      'inlineKeyboard': [
        [
          {'text': 'Первый', 'callbackData': 'first'},
          {'text': 1, 'callbackData': 'invalid'},
          {'text': 'Третий', 'callbackData': 'third'},
        ],
        'invalid row',
        [
          {'text': 'Нижний', 'callbackData': 'bottom'},
        ],
      ],
      'other': true,
    };
    final message = Message.fromMap({
      'id': 10,
      'additionalData': jsonEncode(raw),
    });
    final rows = message.additionalData!.inlineKeyboard;
    expect(rows.length, 2);
    expect(rows[0].buttons.map((button) => button.button), [0, 2]);
    expect(rows[1].index, 2);
    expect(rows[1].buttons.single.row, 2);
    expect(message.copyWith(text: 'Изменено').toMap()['additionalData'], raw);
  });

  test('pressButton posts exact form fields and parses callback id', () async {
    late http.Request request;
    final client = HttpClientService(
      client: MockClient((sent) async {
        request = sent;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'id': 87},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      secureStorage: _Storage(),
    );
    final result = await BotButtonRepositoryImpl(
      client,
    ).pressButton(messageId: 10, row: 2, button: 0);
    expect(result.getOrElse(() => -1), 87);
    expect(request.url.path, '/v1/bots/pressButton.php');
    expect(request.bodyFields, {
      'keySession': 'session-key',
      'messageId': '10',
      'row': '2',
      'button': '0',
    });
  });

  test('bloc tracks pending button and ignores a duplicate press', () async {
    final bus = WsEventBus();
    final repository = _BotButtons();
    final bloc = MessageBloc(
      _Messages(),
      _Reactions(),
      _Chats(),
      bus,
      repository,
    );
    addTearDown(() async {
      await bloc.close();
      bus.dispose();
    });
    bloc.add(
      GetMessages(
        chatId: 4,
        entityId: 4,
        entityType: EntityType.chat,
        lastIdMessage: 0,
      ),
    );
    await bloc.stream.firstWhere((state) => state is MessageLoaded);
    final event = PressBotButton(chatId: 4, messageId: 10, row: 0, button: 1);
    bloc.add(event);
    await bloc.stream.firstWhere(
      (state) =>
          state is MessageLoaded &&
          state.botButtonPresses[botButtonPressKey(10, 0, 1)]?.status ==
              BotButtonPressStatus.pending,
    );
    bloc.add(event);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(repository.calls, 1);
    repository.completer.complete(const Right(87));
    await bloc.stream.firstWhere(
      (state) =>
          state is MessageLoaded &&
          !state.botButtonPresses.containsKey(botButtonPressKey(10, 0, 1)),
    );
  });
}
