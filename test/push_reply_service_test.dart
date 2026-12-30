import 'dart:convert';

import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/push_reply_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeStorage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'session-token';
}

http.Response _jsonResp(Map<String, dynamic> body, [int status = 200]) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  group('PushReplyService', () {
    test('isReplyablePayload accepts message pushes with chatId and rejects calls/requests', () {
      expect(
        PushReplyService.isReplyablePayload({
          'type': 'new_message',
          'chatId': '42',
        }),
        isTrue,
      );
      expect(
        PushReplyService.isReplyablePayload({
          'type': 'server_message',
          'chatId': '100',
          'serverId': '5',
        }),
        isTrue,
      );
      expect(
        PushReplyService.isReplyablePayload({
          'type': 'new_call',
          'chatId': '42',
        }),
        isFalse,
      );
      expect(
        PushReplyService.isReplyablePayload({'type': 'friend_request'}),
        isFalse,
      );
      expect(
        PushReplyService.isReplyablePayload({'type': 'new_message'}),
        isFalse,
      );
    });

    test('sendReply posts to messages/create.php for direct chat and server channel', () async {
      final multipartBodies = <String>[];
      var channelLookupCalled = false;

      final client = MockClient((request) async {
        if (request.url.path == '/v1/channelsServer/get.php') {
          channelLookupCalled = true;
          expect(request.url.queryParameters['id'], '77');
          return _jsonResp({
            'success': true,
            'data': {'id': 77, 'serverId': 9, 'chatId': 300},
          });
        }
        if (request.url.path == '/v1/messages/create.php') {
          multipartBodies.add(utf8.decode(request.bodyBytes));
          return _jsonResp({
            'success': true,
            'data': {'id': 999},
          });
        }
        return _jsonResp({'success': false}, 404);
      });

      final httpClient = HttpClientService(
        client: client,
        secureStorage: _FakeStorage(),
      );
      addTearDown(httpClient.dispose);
      final service = PushReplyService(httpClient: httpClient);

      // Direct / group chat reply
      final dmResult = await service.sendReply(
        payloadData: {'type': 'new_message', 'chatId': '42'},
        text: '  Привет!  ',
      );
      expect(dmResult.isRight(), isTrue);
      expect(multipartBodies.last, contains('name="chatId"\r\n\r\n42'));
      expect(multipartBodies.last, contains('name="entityId"\r\n\r\n42'));
      expect(multipartBodies.last, contains('name="entityType"\r\n\r\nchat'));
      expect(multipartBodies.last, contains('Привет!'));

      // Server channel reply with channelId lookup
      final serverResult = await service.sendReply(
        payloadData: {
          'type': 'server_message',
          'chatId': '300',
          'channelId': '77',
        },
        text: 'Уже иду',
      );
      expect(serverResult.isRight(), isTrue);
      expect(channelLookupCalled, isTrue);
      expect(multipartBodies.last, contains('name="chatId"\r\n\r\n300'));
      expect(multipartBodies.last, contains('name="entityId"\r\n\r\n9'));
      expect(
        multipartBodies.last,
        contains('name="entityType"\r\n\r\nserver'),
      );
      expect(multipartBodies.last, contains('Уже иду'));

      // Empty text rejected
      final emptyResult = await service.sendReply(
        payloadData: {'type': 'new_message', 'chatId': '42'},
        text: '   ',
      );
      expect(emptyResult.isLeft(), isTrue);
    });
  });
}
