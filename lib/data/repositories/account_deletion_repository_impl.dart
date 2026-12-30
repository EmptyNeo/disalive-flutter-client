import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/account_deletion.dart';
import 'package:disalive/domain/repositories/account_deletion_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';

class AccountDeletionRepositoryImpl implements AccountDeletionRepository {
  const AccountDeletionRepositoryImpl(this._httpClient);

  final HttpClientService _httpClient;

  @override
  Future<Either<Failure, AccountDeletionStatus>> getStatus() {
    return _httpClient.postJson<AccountDeletionStatus>(
      endpoint: 'users/delete/status.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: const {},
      fromJson: (json) => AccountDeletionStatus.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }

  @override
  Future<Either<Failure, String>> sendDeleteCode({required String password}) {
    return _httpClient.postFormData<String>(
      endpoint: 'mail/send.php',
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'type': 'delete-account',
        'password': password,
      },
      fromJson: (json) {
        if (json is Map && json['verificationMethod'] != null) {
          return json['verificationMethod'].toString().toLowerCase();
        }
        return 'email';
      },
    );
  }

  @override
  Future<Either<Failure, AccountDeletionRequestResult>> requestDeletion({
    required String password,
    required String inputCode,
  }) {
    return _httpClient.postJson<AccountDeletionRequestResult>(
      endpoint: 'users/delete/request.php',
      apiType: ApiType.v1,
      requireAuth: true,
      includeResponseMessage: true,
      data: {
        'password': password,
        'inputCode': inputCode.trim(),
      },
      fromJson: (json) => AccountDeletionRequestResult.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }
}
