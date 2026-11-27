import 'dart:convert';
import 'package:disalive/data/repositories/poll_repository_impl.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/responses/message_response.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/models/ws/ws_event.dart';
import 'package:disalive/domain/repositories/message_repository.dart';
import 'package:disalive/domain/repositories/poll_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/features/polls/bloc/poll_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Storage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'session';
}

class _Messages implements MessageRepository {
  MessagesResponse? page;
  @override
  MessagesResponse? getCached(int id) => page;
  @override
  void cacheMessages(int id, List<Message> messages) =>
      page = MessagesResponse(messages: messages, actions: const []);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Users implements UserRepository {
  @override
  UserModel? getCurrentUser() => const UserModel(id: 9);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Polls implements PollRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> update(
  int version, {
  List<String>? votes,
  int? voter,
  List<String>? selected,
}) => {
  'messageId': 5,
  'chatId': 7,
  'voterUserId': ?voter,
  'selectedAnswers': ?selected,
  'poll': {
    'version': version,
    'question': 'Вопрос',
    'multiple': true,
    'totalVoters': version,
    'counts': {'a': version},
    'options': [
      {'id': 'a', 'text': 'Да', 'emoji': ':smile:'},
    ],
    'myVotes': ?votes,
  },
};
void main() {
  test('create and update send poll JSON and entity context to API', () async {
    final requests = <http.Request>[];
    final repository = PollRepositoryImpl(
      HttpClientService(
        secureStorage: _Storage(),
        client: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({
              'success': true,
              'data': request.url.path.endsWith('create.php')
                  ? {
                      'message': {
                        'id': 5,
                        'chatId': 7,
                        'additionalData': {'poll': update(0)['poll']},
                      },
                    }
                  : update(1, votes: ['a']),
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
    );
    const entity = EntityKey(entityId: 3, entityType: EntityType.server);
    final draft = {
      'question': 'Вопрос',
      'answers': [
        {'text': 'Да', 'emoji': ':smile:'},
        {'text': 'Нет', 'emoji': null},
      ],
      'duration': 86400,
      'multiple': true,
    };
    final created = await repository.create(7, entity, draft);
    expect(created.isRight(), true);
    expect(requests.first.url.path, '/v1/messages/create.php');
    expect(jsonDecode(requests.first.bodyFields['poll']!), draft);
    expect(requests.first.bodyFields['entityId'], '3');
    final voted = await repository.update(7, 5, entity, 'vote', ['a']);
    expect(voted.isRight(), true);
    expect(requests.last.url.path, '/v1/messages/poll.php');
    expect(requests.last.bodyFields['answers'], '["a"]');
    expect(requests.last.bodyFields['action'], 'vote');
    expect(requests.last.bodyFields['keySession'], 'session');
  });

  test(
    'websocket updates preserve own ballot and reject older results',
    () async {
      final bus = WsEventBus();
      final messages = _Messages()
        ..page = MessagesResponse(
          messages: [
            Message.fromMap({
              'id': 5,
              'chatId': 7,
              'additionalData': {
                'poll': update(1, votes: ['a'])['poll'],
              },
            }),
          ],
          actions: const [],
        );
      final bloc = PollBloc(_Polls(), messages, _Users(), bus);
      addTearDown(() async {
        await bloc.close();
        bus.dispose();
      });
      bus.dispatch(
        WsEvent(
          table: 'Poll',
          action: ActionType.update,
          data: update(2, voter: 99, selected: []),
          isSelf: false,
        ),
      );
      await bloc.stream.firstWhere((s) => s.polls[5]?.version == 2);
      expect(bloc.state.polls[5]!.myVotes, ['a']);
      expect(messages.page!.messages.single.additionalData!.poll!.version, 2);
      bloc.add(PollReceived(update(1, votes: [])));
      bloc.add(PollReceived(update(3, voter: 9, selected: [])));
      await bloc.stream.firstWhere((s) => s.polls[5]?.version == 3);
      expect(bloc.state.polls[5]!.myVotes, isEmpty);
      expect(bloc.state.polls[5]!.count('a'), 3);
    },
  );

  test(
    'older personal snapshot fills missing votes without downgrading counts',
    () async {
      final bus = WsEventBus();
      final bloc = PollBloc(_Polls(), _Messages(), _Users(), bus);
      addTearDown(() async {
        await bloc.close();
        bus.dispose();
      });
      bloc.add(PollReceived(update(4)));
      await bloc.stream.firstWhere((s) => s.polls[5]?.version == 4);
      bloc.add(PollReceived(update(1, votes: ['a'])));
      await bloc.stream.firstWhere((s) => s.polls[5]?.myVotes != null);
      expect(bloc.state.polls[5]!.version, 4);
      expect(bloc.state.polls[5]!.totalVoters, 4);
      expect(bloc.state.polls[5]!.myVotes, ['a']);
    },
  );
}
