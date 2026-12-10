import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/domain/repositories/avatar_decoration_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';

class AvatarDecorationRepositoryImpl implements AvatarDecorationRepository {
  AvatarDecorationRepositoryImpl(this._httpClient);

  final HttpClientService _httpClient;
  List<AvatarDecoration>? _available;
  final Map<int, AvatarDecoration> _byId = {};

  @override
  Future<Either<Failure, List<AvatarDecoration>>> getAvailable({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _available != null) {
      return Right(List.unmodifiable(_available!));
    }

    final result = await _httpClient.postFormData<List<AvatarDecoration>>(
      endpoint: 'avatarDecorations/get.php',
      apiType: ApiType.v1,
      requireAuth: true,
      fromJson: (json) {
        if (json is! Map) {
          throw const FormatException('Invalid avatar decorations response');
        }
        final rawList = json['decorations'];
        if (rawList is! List) return const [];
        return rawList
            .whereType<Map>()
            .map(
              (item) =>
                  AvatarDecoration.fromMap(Map<String, dynamic>.from(item)),
            )
            .where((item) => item.id > 0)
            .toList();
      },
    );

    result.fold((_) => null, (decorations) {
      _available = List.unmodifiable(decorations);
      cacheDecorations(decorations);
    });
    return result;
  }

  @override
  List<AvatarDecoration> getCached() => _available ?? const [];

  @override
  AvatarDecoration? getByIdCached(int? id) {
    if (id == null || id <= 0) return null;
    return _byId[id];
  }

  @override
  void cacheDecorations(Iterable<AvatarDecoration> decorations) {
    for (final decoration in decorations) {
      if (decoration.id > 0) {
        _byId[decoration.id] = decoration;
      }
    }
  }

  @override
  void clear() {
    _available = null;
    _byId.clear();
  }
}
