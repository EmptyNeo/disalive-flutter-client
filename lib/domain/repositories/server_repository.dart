import 'package:disalive/domain/models/upload_file.dart';

import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/server_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/models/server_tag.dart';
import 'package:equatable/equatable.dart';

class ServerVanityResult extends Equatable {
  const ServerVanityResult({
    required this.serverId,
    this.vanityCode,
    this.shortUrl,
    this.inviteUrl,
  });

  final int serverId;
  final String? vanityCode;
  final String? shortUrl;
  final String? inviteUrl;

  @override
  List<Object?> get props => [serverId, vanityCode, shortUrl, inviteUrl];
}

abstract class ServerRepository {
  Future<Either<Failure, String>> requestDeletionCode(int serverId);

  Future<Either<Failure, bool>> delete(int serverId, String verificationCode);

  Future<Either<Failure, List<ServerTag>>> searchTags(String query);
  Future<Either<Failure, List<Server>>> getFeaturedServerChoices(int ownerId);
  Future<Either<Failure, List<Server>>> get({
    bool isPublic = false,
    ServerType? category,
    String? query,
  });

  Future<Either<Failure, Server>> create(
    String name, {
    String description = '',
    int canInvite = 1,
    int isPrivate = 0,
    bool isAdult = false,
    ServerType? category,
    UploadFile? avatar,
    UploadFile? banner,
    List<String> tags = const [],
  });

  Future<Either<Failure, Server>> update(
    int id,
    String name, {
    String? description,
    int? canInvite,
    int? isPrivate,
    bool? isAdult,
    ServerType? category,
    int? fkMainChannel,
    bool isSetNullMainChannel = false,
    int? fkMainRole,
    bool isSetNullMainRole = false,
    UploadFile? avatar,
    UploadFile? banner,
    bool deleteBanner = false,
    List<String>? tags,
  });

  Future<Either<Failure, ServerVanityResult>> updateVanityCode(
    int serverId,
    String? vanityCode,
  );

  List<Server> getCached();

  void updateCache(List<Server> servers);

  Server? getByIdCached(int id);

  int? get selectedServerId;

  Server? get selectedServer;

  void selectServer(int? serverId);

  void clear();
}
