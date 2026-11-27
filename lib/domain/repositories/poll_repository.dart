import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/message.dart';

abstract class PollRepository {
  Future<Either<Failure, Message>> create(
    int chatId,
    EntityKey entity,
    Map<String, dynamic> poll,
  );
  Future<Either<Failure, Map<String, dynamic>>> update(
    int chatId,
    int messageId,
    EntityKey entity,
    String action,
    List<Object> answers,
  );
}
