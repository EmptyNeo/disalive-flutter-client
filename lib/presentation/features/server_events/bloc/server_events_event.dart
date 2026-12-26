part of 'server_events_bloc.dart';

abstract class ServerEventsEvent extends Equatable {
  const ServerEventsEvent();

  @override
  List<Object?> get props => [];
}

class LoadServerEvents extends ServerEventsEvent {
  const LoadServerEvents(this.serverId, {this.refresh = false});

  final int serverId;
  final bool refresh;

  @override
  List<Object?> get props => [serverId, refresh];
}

class LoadMoreServerEvents extends ServerEventsEvent {
  const LoadMoreServerEvents(this.serverId);

  final int serverId;

  @override
  List<Object?> get props => [serverId];
}

class ToggleEventInterest extends ServerEventsEvent {
  const ToggleEventInterest(this.eventId, {this.interested});

  final int eventId;
  final bool? interested;

  @override
  List<Object?> get props => [eventId, interested];
}

class CreateServerEvent extends ServerEventsEvent {
  const CreateServerEvent({
    required this.serverId,
    required this.locationType,
    this.channelId,
    this.locationText,
    required this.title,
    this.description,
    required this.startsAt,
    this.endsAt,
    this.recurrence = ServerEventRecurrence.none,
    this.cover,
  });

  final int serverId;
  final ServerEventLocationType locationType;
  final int? channelId;
  final String? locationText;
  final String title;
  final String? description;
  final DateTime startsAt;
  final DateTime? endsAt;
  final ServerEventRecurrence recurrence;
  final UploadFile? cover;

  @override
  List<Object?> get props => [
    serverId,
    locationType,
    channelId,
    locationText,
    title,
    description,
    startsAt,
    endsAt,
    recurrence,
    cover,
  ];
}

class UpdateServerEvent extends ServerEventsEvent {
  const UpdateServerEvent({
    required this.eventId,
    this.locationType,
    this.channelId,
    this.locationText,
    this.title,
    this.description,
    this.startsAt,
    this.endsAt,
    this.recurrence,
    this.cover,
    this.deleteCover = false,
  });

  final int eventId;
  final ServerEventLocationType? locationType;
  final int? channelId;
  final String? locationText;
  final String? title;
  final String? description;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final ServerEventRecurrence? recurrence;
  final UploadFile? cover;
  final bool deleteCover;

  @override
  List<Object?> get props => [
    eventId,
    locationType,
    channelId,
    locationText,
    title,
    description,
    startsAt,
    endsAt,
    recurrence,
    cover,
    deleteCover,
  ];
}

class StartServerEvent extends ServerEventsEvent {
  const StartServerEvent(this.eventId);

  final int eventId;

  @override
  List<Object?> get props => [eventId];
}

class EndServerEvent extends ServerEventsEvent {
  const EndServerEvent(this.eventId);

  final int eventId;

  @override
  List<Object?> get props => [eventId];
}

class CancelServerEvent extends ServerEventsEvent {
  const CancelServerEvent(this.eventId);

  final int eventId;

  @override
  List<Object?> get props => [eventId];
}

class DismissActiveEventBanner extends ServerEventsEvent {
  const DismissActiveEventBanner(this.eventId);

  final int eventId;

  @override
  List<Object?> get props => [eventId];
}
