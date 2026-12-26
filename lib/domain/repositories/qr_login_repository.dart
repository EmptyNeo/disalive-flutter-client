import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/qr_login.dart';

abstract interface class QrLoginRepository {
  Future<Either<Failure, QrLoginScanResult>> scan(String token);

  Future<Either<Failure, bool>> confirm(String token);

  Future<Either<Failure, bool>> cancel(String token);
}
