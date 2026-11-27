import 'dart:convert';
import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/repositories/poll_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';

class PollRepositoryImpl implements PollRepository {
  const PollRepositoryImpl(this.http);
  final HttpClientService http;
  Map<String, dynamic> context(int chatId, EntityKey key) => {
    'chatId': chatId,
    'entityId': key.entityId,
    'entityType': key.entityType.value,
  };
  @override
  Future<Either<Failure, Message>> create(
    int chatId,
    EntityKey entity,
    Map<String, dynamic> poll,
  ) => http.postFormData<Message>(
    endpoint: 'messages/create.php',
    data: {...context(chatId, entity), 'poll': jsonEncode(poll)},
    apiType: ApiType.v1,
    requireAuth: true,
    fromJson: (json) =>
        Message.fromMap(Map<String, dynamic>.from(json['message'] as Map)),
  );
  @override
  Future<Either<Failure, Map<String, dynamic>>> update(
    int chatId,
    int messageId,
    EntityKey entity,
    String action,
    List<Object> answers,
  ) => http.postFormData<Map<String, dynamic>>(
    endpoint: 'messages/poll.php',
    data: {
      ...context(chatId, entity),
      'messageId': messageId,
      'action': action,
      'answers': jsonEncode(answers),
    },
    apiType: ApiType.v1,
    requireAuth: true,
    fromJson: (json) => Map<String, dynamic>.from(json as Map),
  );
}
