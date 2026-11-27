import 'package:dartz/dartz.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/repositories/message_pin_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';

class MessagePinRepositoryImpl implements MessagePinRepository {
  final HttpClientService _httpClient = sl<HttpClientService>();

  @override
  Future<Either<Failure, List<Message>>> getPinned({
    required int chatId,
    required int entityId,
    required EntityType entityType,
    required int limit,
    required int lastIdMessage,
  }) => _httpClient.postFormData<List<Message>>(
    endpoint: 'messages/get.php',
    data: {
      'chatId': chatId,
      'entityId': entityId,
      'entityType': entityType.value,
      'limit': limit,
      'lastIdMessage': lastIdMessage,
      'pinnedOnly': '1',
    },
    apiType: ApiType.v1,
    requireAuth: true,
    fromJson: (json) => ((json as Map<String, dynamic>)['messages'] as List)
        .map((item) => Message.fromMap(item as Map<String, dynamic>))
        .toList(),
  );

  @override
  Future<Either<Failure, bool>> setPinned({
    required int chatId,
    required int messageId,
    required int entityId,
    required EntityType entityType,
    required bool pinned,
  }) => _httpClient.postFormData<bool>(
    endpoint: 'pins/toggle.php',
    data: {
      'chatId': chatId,
      'messageId': messageId,
      'entityId': entityId,
      'entityType': entityType.value,
      'pinned': pinned ? '1' : '0',
    },
    apiType: ApiType.v1,
    requireAuth: true,
    fromJson: (json) => json is Map && json['isPinned'] == pinned,
  );
}
