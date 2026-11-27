import 'package:disalive/domain/models/push_message_target.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('server message target uses server and channel identifiers', () {
    final target = PushMessageTarget.fromData({
      'chatId': '120',
      'serverId': '8',
      'channelId': '31',
    });
    expect(target.chatId, 120);
    expect(target.serverId, 8);
    expect(target.channelId, 31);
    expect(target.isServerMessage, isTrue);
  });

  test('entity context and legacy chat-only payloads are supported', () {
    final entityTarget = PushMessageTarget.fromData({
      'entityType': 'SERVER',
      'entityId': '8',
      'chatId': '120',
    });
    expect(entityTarget.serverId, 8);
    expect(
      PushMessageTarget.fromData({'chatId': '120'}).isServerMessage,
      isFalse,
    );
    expect(PushMessageTarget.fromData({'chatId': '0'}).chatId, isNull);
  });
}
