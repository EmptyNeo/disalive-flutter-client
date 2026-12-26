import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/enums/server_event_location_type.dart';
import 'package:disalive/domain/enums/server_event_recurrence.dart';
import 'package:disalive/domain/enums/server_event_status.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/server_event.dart';
import 'package:disalive/domain/models/upload_file.dart';
import 'package:disalive/domain/repositories/server_event_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';

class ServerEventRepositoryImpl implements ServerEventRepository {
  ServerEventRepositoryImpl(this._httpClient);

  static const String _endpoint = 'servers/events.php';

  final HttpClientService _httpClient;
  final Map<int, ServerEventsPage> _firstPageCache = {};

  @override
  ServerEventsPage? getCached(int serverId) => _firstPageCache[serverId];

  @override
  void clearCache([int? serverId]) {
    if (serverId == null) {
      _firstPageCache.clear();
    } else {
      _firstPageCache.remove(serverId);
    }
  }

  @override
  Future<Either<Failure, ServerEventsPage>> list({
    required int serverId,
    int page = 1,
    int limit = 15,
  }) async {
    final clampedLimit = limit.clamp(1, 50);
    final result = await _httpClient.postFormData<ServerEventsPage>(
      endpoint: _endpoint,
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'list',
        'serverId': serverId.toString(),
        'page': page.toString(),
        'limit': clampedLimit.toString(),
      },
      fromJson: (json) => ServerEventsPage.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );

    return result.map((eventsPage) {
      if (page == 1) {
        _firstPageCache[serverId] = eventsPage;
      }
      return eventsPage;
    });
  }

  @override
  Future<Either<Failure, ServerEventDetailsResult>> get(int eventId) async {
    return _httpClient.postFormData<ServerEventDetailsResult>(
      endpoint: _endpoint,
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'get',
        'eventId': eventId.toString(),
      },
      fromJson: (json) => ServerEventDetailsResult.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }

  @override
  Future<Either<Failure, ServerEventInterestedPage>> getInterested({
    required int eventId,
    int page = 1,
    int limit = 20,
  }) async {
    final clampedLimit = limit.clamp(1, 50);
    return _httpClient.postFormData<ServerEventInterestedPage>(
      endpoint: _endpoint,
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': 'interested',
        'eventId': eventId.toString(),
        'page': page.toString(),
        'limit': clampedLimit.toString(),
      },
      fromJson: (json) => ServerEventInterestedPage.fromMap(
        Map<String, dynamic>.from(json as Map),
      ),
    );
  }

  @override
  Future<Either<Failure, ServerEventToggleInterestResult>> toggleInterest({
    required int eventId,
    bool? interested,
  }) async {
    final data = <String, dynamic>{
      'action': 'toggleInterest',
      'eventId': eventId.toString(),
      if (interested != null) 'interested': interested ? '1' : '0',
    };

    final result = await _httpClient
        .postFormData<ServerEventToggleInterestResult>(
          endpoint: _endpoint,
          apiType: ApiType.v1,
          requireAuth: true,
          data: data,
          fromJson: (json) => ServerEventToggleInterestResult.fromMap(
            Map<String, dynamic>.from(json as Map),
          ),
        );

    return result.map((toggleResult) {
      _syncInterestInCache(toggleResult);
      return toggleResult;
    });
  }

  @override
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
  }) async {
    final fields = <String, dynamic>{
      'action': 'create',
      'serverId': serverId.toString(),
      'locationType': locationType.value,
      if (locationType == ServerEventLocationType.voice && channelId != null)
        'channelId': channelId.toString(),
      if (locationType == ServerEventLocationType.external &&
          locationText != null)
        'locationText': locationText.trim(),
      'title': title.trim(),
      if (description != null) 'description': description.trim(),
      'startsAt': formatApiDateTime(startsAt),
      if (endsAt != null) 'endsAt': formatApiDateTime(endsAt),
      'recurrence': recurrence.value,
    };

    final Either<Failure, ServerEvent> result = cover != null
        ? await _httpClient.postMultipart<ServerEvent>(
            endpoint: _endpoint,
            apiType: ApiType.v1,
            requireAuth: true,
            data: fields,
            files: {
              'cover': [cover],
            },
            fromJson: _parseEventResponse,
          )
        : await _httpClient.postFormData<ServerEvent>(
            endpoint: _endpoint,
            apiType: ApiType.v1,
            requireAuth: true,
            data: fields,
            fromJson: _parseEventResponse,
          );

    return result.map((created) {
      _upsertEventInCache(created, isCreate: true);
      return created;
    });
  }

  @override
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
  }) async {
    final fields = <String, dynamic>{
      'action': 'update',
      'eventId': eventId.toString(),
      if (locationType != null) 'locationType': locationType.value,
      if (channelId != null) 'channelId': channelId.toString(),
      if (locationText != null) 'locationText': locationText.trim(),
      if (title != null) 'title': title.trim(),
      if (description != null) 'description': description.trim(),
      if (startsAt != null) 'startsAt': formatApiDateTime(startsAt),
      if (endsAt != null) 'endsAt': formatApiDateTime(endsAt),
      if (recurrence != null) 'recurrence': recurrence.value,
      if (deleteCover) 'deleteCover': '1',
    };

    final Either<Failure, ServerEvent> result = cover != null
        ? await _httpClient.postMultipart<ServerEvent>(
            endpoint: _endpoint,
            apiType: ApiType.v1,
            requireAuth: true,
            data: fields,
            files: {
              'cover': [cover],
            },
            fromJson: _parseEventResponse,
          )
        : await _httpClient.postFormData<ServerEvent>(
            endpoint: _endpoint,
            apiType: ApiType.v1,
            requireAuth: true,
            data: fields,
            fromJson: _parseEventResponse,
          );

    return result.map((updated) {
      _upsertEventInCache(updated);
      return updated;
    });
  }

  @override
  Future<Either<Failure, ServerEvent>> start(int eventId) =>
      _changeStatus(action: 'start', eventId: eventId);

  @override
  Future<Either<Failure, ServerEvent>> end(int eventId) =>
      _changeStatus(action: 'end', eventId: eventId);

  @override
  Future<Either<Failure, ServerEvent>> cancel(int eventId) =>
      _changeStatus(action: 'cancel', eventId: eventId);

  Future<Either<Failure, ServerEvent>> _changeStatus({
    required String action,
    required int eventId,
  }) async {
    final result = await _httpClient.postFormData<ServerEvent>(
      endpoint: _endpoint,
      apiType: ApiType.v1,
      requireAuth: true,
      data: {
        'action': action,
        'eventId': eventId.toString(),
      },
      fromJson: _parseEventResponse,
    );

    return result.map((updated) {
      _upsertEventInCache(updated);
      return updated;
    });
  }

  ServerEvent _parseEventResponse(dynamic json) {
    final map = Map<String, dynamic>.from(json as Map);
    final rawEvent = map['event'];
    if (rawEvent is Map) {
      return ServerEvent.fromMap(Map<String, dynamic>.from(rawEvent));
    }
    return ServerEvent.fromMap(map);
  }

  void _syncInterestInCache(ServerEventToggleInterestResult toggle) {
    for (final entry in _firstPageCache.entries.toList()) {
      final page = entry.value;
      var changed = false;
      final updatedEvents = page.events.map((event) {
        if (event.id != toggle.eventId) return event;
        changed = true;
        return event.copyWith(
          isInterested: toggle.isInterested,
          interestedCount: toggle.interestedCount,
        );
      }).toList();

      ServerEvent? updatedActive = page.activeEvent;
      if (updatedActive != null && updatedActive.id == toggle.eventId) {
        changed = true;
        updatedActive = updatedActive.copyWith(
          isInterested: toggle.isInterested,
          interestedCount: toggle.interestedCount,
        );
      }

      if (changed) {
        _firstPageCache[entry.key] = page.copyWith(
          events: updatedEvents,
          activeEvent: updatedActive,
        );
      }
    }
  }

  void _upsertEventInCache(ServerEvent event, {bool isCreate = false}) {
    final cached = _firstPageCache[event.serverId];
    if (cached == null) return;

    final list = List<ServerEvent>.from(cached.events);
    final index = list.indexWhere((e) => e.id == event.id);
    final isRemovedStatus =
        event.status == ServerEventStatus.completed ||
        event.status == ServerEventStatus.canceled;

    var total = cached.total;

    if (isRemovedStatus) {
      if (index != -1) {
        list.removeAt(index);
        if (total > 0) total--;
      }
    } else if (index != -1) {
      list[index] = event;
    } else if (isCreate) {
      list.add(event);
      total++;
    }

    list.sort(_compareEvents);

    final activeEvents = list.where((e) => e.isActive).toList();
    final nextActive = activeEvents.isNotEmpty ? activeEvents.first : null;

    _firstPageCache[event.serverId] = cached.copyWith(
      events: list,
      total: total,
      activeCount: activeEvents.length,
      activeEvent: nextActive,
      clearActiveEvent: nextActive == null,
    );
  }

  static int _compareEvents(ServerEvent a, ServerEvent b) {
    if (a.isActive != b.isActive) {
      return a.isActive ? -1 : 1;
    }
    return a.startsAt.compareTo(b.startsAt);
  }

  static String formatApiDateTime(DateTime dateTime) {
    String pad(int v) => v.toString().padLeft(2, '0');
    return '${dateTime.year.toString().padLeft(4, '0')}-'
        '${pad(dateTime.month)}-'
        '${pad(dateTime.day)} '
        '${pad(dateTime.hour)}:'
        '${pad(dateTime.minute)}:'
        '${pad(dateTime.second)}';
  }
}
