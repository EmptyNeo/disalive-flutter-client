import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/repositories/bot_button_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';

class BotButtonRepositoryImpl implements BotButtonRepository {
  const BotButtonRepositoryImpl(this._httpClient);

  final HttpClientService _httpClient;

  @override
  Future<Either<Failure, int>> pressButton({
    required int messageId,
    required int row,
    required int button,
  }) => _httpClient.postFormData<int>(
    endpoint: 'bots/pressButton.php',
    data: {'messageId': messageId, 'row': row, 'button': button},
    apiType: ApiType.v1,
    requireAuth: true,
    fromJson: (json) {
      if (json is! Map) {
        throw const FormatException('Invalid bot callback response');
      }
      final id = json['id'];
      final parsed = id is int ? id : int.tryParse('$id');
      if (parsed == null || parsed <= 0) {
        throw const FormatException('Invalid bot callback id');
      }
      return parsed;
    },
  );
}
