import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/message.dart';

abstract class MessagePinRepository {
  Future<Either<Failure, List<Message>>> getPinned({
    required int chatId,
    required int entityId,
    required EntityType entityType,
    required int limit,
    required int lastIdMessage,
  });

  Future<Either<Failure, bool>> setPinned({
    required int chatId,
    required int messageId,
    required int entityId,
    required EntityType entityType,
    required bool pinned,
  });
}
