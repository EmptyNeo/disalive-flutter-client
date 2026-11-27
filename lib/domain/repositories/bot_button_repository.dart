import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';

abstract class BotButtonRepository {
  Future<Either<Failure, int>> pressButton({
    required int messageId,
    required int row,
    required int button,
  });
}
