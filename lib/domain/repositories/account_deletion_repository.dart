import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/account_deletion.dart';

abstract interface class AccountDeletionRepository {
  Future<Either<Failure, AccountDeletionStatus>> getStatus();

  Future<Either<Failure, String>> sendDeleteCode({required String password});

  Future<Either<Failure, AccountDeletionRequestResult>> requestDeletion({
    required String password,
    required String inputCode,
  });
}
