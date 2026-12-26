import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/server_event_location_type.dart';
import 'package:disalive/domain/enums/server_event_recurrence.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/server_event.dart';
import 'package:disalive/domain/models/upload_file.dart';

abstract class ServerEventRepository {
  ServerEventsPage? getCached(int serverId);

  void clearCache([int? serverId]);

  Future<Either<Failure, ServerEventsPage>> list({
    required int serverId,
    int page = 1,
    int limit = 15,
  });

  Future<Either<Failure, ServerEventDetailsResult>> get(int eventId);

  Future<Either<Failure, ServerEventInterestedPage>> getInterested({
    required int eventId,
    int page = 1,
    int limit = 20,
  });

  Future<Either<Failure, ServerEventToggleInterestResult>> toggleInterest({
    required int eventId,
    bool? interested,
  });

  Future<Either<Failure, ServerEvent>> create({
    required int serverId,
    required ServerEventLocationType locationType,
    int? channelId,
    String? locationText,
    required String title,
    String? description,
    required DateTime startsAt,
    DateTime? endsAt,
    ServerEventRecurrence recurrence = ServerEventRecurrence.none,
    UploadFile? cover,
  });

  Future<Either<Failure, ServerEvent>> update({
    required int eventId,
    ServerEventLocationType? locationType,
    int? channelId,
    String? locationText,
    String? title,
    String? description,
    DateTime? startsAt,
    DateTime? endsAt,
    ServerEventRecurrence? recurrence,
    UploadFile? cover,
    bool deleteCover = false,
  });

  Future<Either<Failure, ServerEvent>> start(int eventId);

  Future<Either<Failure, ServerEvent>> end(int eventId);

  Future<Either<Failure, ServerEvent>> cancel(int eventId);
}
