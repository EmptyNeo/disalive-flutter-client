import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/qr_login.dart';
import 'package:disalive/domain/repositories/qr_login_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/presentation/utils/data_parser.dart';

class QrLoginRepositoryImpl implements QrLoginRepository {
  const QrLoginRepositoryImpl(this._httpClient);

  static const String _endpoint = 'auth/qr.php';

  final HttpClientService _httpClient;

  @override
  Future<Either<Failure, QrLoginScanResult>> scan(String token) {
    return _httpClient.postFormData<QrLoginScanResult>(
      endpoint: _endpoint,
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'scan',
        'token': token,
      },
      fromJson: (json) => QrLoginScanResult.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }

  @override
  Future<Either<Failure, bool>> confirm(String token) {
    return _httpClient.postFormData<bool>(
      endpoint: _endpoint,
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'confirm',
        'token': token,
      },
      fromJson: (json) {
        if (json is Map) {
          final confirmed = DataParser.parseBool(json['confirmed']);
          if (confirmed != null) return confirmed;
          return json['status']?.toString() == 'confirmed';
        }
        return true;
      },
    );
  }

  @override
  Future<Either<Failure, bool>> cancel(String token) {
    return _httpClient.postFormData<bool>(
      endpoint: _endpoint,
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'cancel',
        'token': token,
      },
      fromJson: (json) {
        if (json is Map) {
          final cancelled = DataParser.parseBool(json['cancelled']);
          if (cancelled != null) return cancelled;
          return json['status']?.toString() == 'cancelled';
        }
        return true;
      },
    );
  }
}
