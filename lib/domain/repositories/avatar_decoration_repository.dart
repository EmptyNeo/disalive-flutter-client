import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';

abstract class AvatarDecorationRepository {
  Future<Either<Failure, List<AvatarDecoration>>> getAvailable({
    bool forceRefresh = false,
  });

  List<AvatarDecoration> getCached();

  AvatarDecoration? getByIdCached(int? id);

  void cacheDecorations(Iterable<AvatarDecoration> decorations);

  void clear();
}
