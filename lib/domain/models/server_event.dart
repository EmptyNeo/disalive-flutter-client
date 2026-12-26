import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/enums/server_event_location_type.dart';
import 'package:disalive/domain/enums/server_event_recurrence.dart';
import 'package:disalive/domain/enums/server_event_status.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class ServerEvent extends Equatable {
  const ServerEvent({
    required this.id,
    required this.serverId,
    this.serverName,
    this.serverAvatar,
    required this.creatorId,
    this.creator,
    required this.locationType,
    this.channelId,
    this.channelName,
    this.channelChatId,
    this.locationText,
    required this.title,
    this.description,
    required this.startsAt,
    this.endsAt,
    this.recurrence = ServerEventRecurrence.none,
    this.coverPath,
    this.status = ServerEventStatus.scheduled,
    this.interestedCount = 0,
    this.isInterested = false,
    this.createdAt,
  });

  final int id;
  final int serverId;
  final String? serverName;
  final String? serverAvatar;
  final int creatorId;
  final UserModel? creator;
  final ServerEventLocationType locationType;
  final int? channelId;
  final String? channelName;
  final int? channelChatId;
  final String? locationText;
  final String title;
  final String? description;
  final DateTime startsAt;
  final DateTime? endsAt;
  final ServerEventRecurrence recurrence;
  final String? coverPath;
  final ServerEventStatus status;
  final int interestedCount;
  final bool isInterested;
  final DateTime? createdAt;

  bool get isActive => status == ServerEventStatus.active;
  bool get isScheduled => status == ServerEventStatus.scheduled;
  bool get isCompleted => status == ServerEventStatus.completed;
  bool get isCanceled => status == ServerEventStatus.canceled;
  bool get isVoice => locationType == ServerEventLocationType.voice;
  bool get isExternal => locationType == ServerEventLocationType.external;
  bool get isRecurring => recurrence != ServerEventRecurrence.none;

  bool get isNew {
    if (!isScheduled || createdAt == null) return false;
    final age = DateTime.now().difference(createdAt!);
    return age.inHours < 24 && !age.isNegative;
  }

  String get shareUrl => 'https://disalive.ru/app/?event=$id';

  String get locationDisplay {
    if (isVoice) {
      final name = channelName?.trim();
      if (name != null && name.isNotEmpty) return name;
      return 'Голосовой канал';
    }
    final text = locationText?.trim();
    if (text != null && text.isNotEmpty) return text;
    return 'В другом месте';
  }

  factory ServerEvent.fromMap(Map<String, dynamic> map) {
    final creatorRaw = map['creator'];
    final creator = creatorRaw is Map
        ? UserModel.fromMap(Map<String, dynamic>.from(creatorRaw))
        : null;

    return ServerEvent(
      id: DataParser.parseInt(map['id']) ?? 0,
      serverId: DataParser.parseInt(map['serverId']) ?? 0,
      serverName: _parseOptionalString(map['serverName']),
      serverAvatar: _resolveOptionalImageUrl(map['serverAvatar']),
      creatorId: DataParser.parseInt(map['creatorId']) ?? creator?.id ?? 0,
      creator: creator,
      locationType: ServerEventLocationType.fromString(
        map['locationType']?.toString(),
      ),
      channelId: DataParser.parseInt(map['channelId']),
      channelName: _parseOptionalString(map['channelName']),
      channelChatId: DataParser.parseInt(map['channelChatId']),
      locationText: _parseOptionalString(map['locationText']),
      title: map['title']?.toString() ?? '',
      description: _parseOptionalString(map['description']),
      startsAt: _parseDateTime(map['startsAt']) ?? DateTime.now(),
      endsAt: _parseDateTime(map['endsAt']),
      recurrence: ServerEventRecurrence.fromString(
        map['recurrence']?.toString(),
      ),
      coverPath: _resolveOptionalImageUrl(map['coverPath']),
      status: ServerEventStatus.fromString(map['status']?.toString()),
      interestedCount: DataParser.parseInt(map['interestedCount']) ?? 0,
      isInterested: DataParser.parseBool(map['isInterested']) ?? false,
      createdAt: _parseDateTime(map['createdAt']),
    );
  }

  ServerEvent copyWith({
    int? id,
    int? serverId,
    String? serverName,
    String? serverAvatar,
    int? creatorId,
    UserModel? creator,
    ServerEventLocationType? locationType,
    int? channelId,
    bool clearChannelId = false,
    String? channelName,
    bool clearChannelName = false,
    int? channelChatId,
    bool clearChannelChatId = false,
    String? locationText,
    bool clearLocationText = false,
    String? title,
    String? description,
    bool clearDescription = false,
    DateTime? startsAt,
    DateTime? endsAt,
    bool clearEndsAt = false,
    ServerEventRecurrence? recurrence,
    String? coverPath,
    bool clearCoverPath = false,
    ServerEventStatus? status,
    int? interestedCount,
    bool? isInterested,
    DateTime? createdAt,
  }) {
    return ServerEvent(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      serverName: serverName ?? this.serverName,
      serverAvatar: serverAvatar ?? this.serverAvatar,
      creatorId: creatorId ?? this.creatorId,
      creator: creator ?? this.creator,
      locationType: locationType ?? this.locationType,
      channelId: clearChannelId ? null : (channelId ?? this.channelId),
      channelName: clearChannelName ? null : (channelName ?? this.channelName),
      channelChatId: clearChannelChatId
          ? null
          : (channelChatId ?? this.channelChatId),
      locationText: clearLocationText
          ? null
          : (locationText ?? this.locationText),
      title: title ?? this.title,
      description: clearDescription ? null : (description ?? this.description),
      startsAt: startsAt ?? this.startsAt,
      endsAt: clearEndsAt ? null : (endsAt ?? this.endsAt),
      recurrence: recurrence ?? this.recurrence,
      coverPath: clearCoverPath ? null : (coverPath ?? this.coverPath),
      status: status ?? this.status,
      interestedCount: interestedCount ?? this.interestedCount,
      isInterested: isInterested ?? this.isInterested,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static String? _parseOptionalString(dynamic value) {
    if (value == null) return null;
    final text = value.toString();
    return text.isEmpty ? null : text;
  }

  static String? _resolveOptionalImageUrl(dynamic value) {
    final raw = _parseOptionalString(value)?.trim();
    if (raw == null || raw.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(raw);
    return resolved.isEmpty ? null : resolved;
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    final normalized = raw.contains(' ') && !raw.contains('T')
        ? raw.replaceFirst(' ', 'T')
        : raw;
    return DateTime.tryParse(normalized);
  }

  @override
  List<Object?> get props => [
    id,
    serverId,
    serverName,
    serverAvatar,
    creatorId,
    creator,
    locationType,
    channelId,
    channelName,
    channelChatId,
    locationText,
    title,
    description,
    startsAt,
    endsAt,
    recurrence,
    coverPath,
    status,
    interestedCount,
    isInterested,
    createdAt,
  ];
}

class ServerEventsPage extends Equatable {
  const ServerEventsPage({
    required this.events,
    required this.total,
    required this.activeCount,
    this.activeEvent,
    required this.page,
    required this.limit,
    required this.hasMore,
    required this.canManage,
  });

  final List<ServerEvent> events;
  final int total;
  final int activeCount;
  final ServerEvent? activeEvent;
  final int page;
  final int limit;
  final bool hasMore;
  final bool canManage;

  factory ServerEventsPage.fromMap(Map<String, dynamic> map) {
    final rawEvents = map['events'];
    final events = rawEvents is List
        ? rawEvents
              .whereType<Map>()
              .map((item) => ServerEvent.fromMap(Map<String, dynamic>.from(item)))
              .toList()
        : const <ServerEvent>[];

    final rawActiveEvent = map['activeEvent'];
    final activeEvent = rawActiveEvent is Map
        ? ServerEvent.fromMap(Map<String, dynamic>.from(rawActiveEvent))
        : null;

    return ServerEventsPage(
      events: events,
      total: DataParser.parseInt(map['total']) ?? events.length,
      activeCount:
          DataParser.parseInt(map['activeCount']) ??
          events.where((e) => e.isActive).length,
      activeEvent: activeEvent,
      page: DataParser.parseInt(map['page']) ?? 1,
      limit: DataParser.parseInt(map['limit']) ?? 15,
      hasMore: DataParser.parseBool(map['hasMore']) ?? false,
      canManage: DataParser.parseBool(map['canManage']) ?? false,
    );
  }

  ServerEventsPage copyWith({
    List<ServerEvent>? events,
    int? total,
    int? activeCount,
    ServerEvent? activeEvent,
    bool clearActiveEvent = false,
    int? page,
    int? limit,
    bool? hasMore,
    bool? canManage,
  }) {
    return ServerEventsPage(
      events: events ?? this.events,
      total: total ?? this.total,
      activeCount: activeCount ?? this.activeCount,
      activeEvent: clearActiveEvent ? null : (activeEvent ?? this.activeEvent),
      page: page ?? this.page,
      limit: limit ?? this.limit,
      hasMore: hasMore ?? this.hasMore,
      canManage: canManage ?? this.canManage,
    );
  }

  @override
  List<Object?> get props => [
    events,
    total,
    activeCount,
    activeEvent,
    page,
    limit,
    hasMore,
    canManage,
  ];
}

class ServerEventInterestedPage extends Equatable {
  const ServerEventInterestedPage({
    required this.users,
    required this.total,
    required this.page,
    required this.limit,
    required this.hasMore,
  });

  final List<UserModel> users;
  final int total;
  final int page;
  final int limit;
  final bool hasMore;

  factory ServerEventInterestedPage.fromMap(Map<String, dynamic> map) {
    final rawUsers = map['users'];
    final users = rawUsers is List
        ? rawUsers
              .whereType<Map>()
              .map((item) => UserModel.fromMap(Map<String, dynamic>.from(item)))
              .toList()
        : const <UserModel>[];

    return ServerEventInterestedPage(
      users: users,
      total: DataParser.parseInt(map['total']) ?? users.length,
      page: DataParser.parseInt(map['page']) ?? 1,
      limit: DataParser.parseInt(map['limit']) ?? 20,
      hasMore: DataParser.parseBool(map['hasMore']) ?? false,
    );
  }

  ServerEventInterestedPage copyWith({
    List<UserModel>? users,
    int? total,
    int? page,
    int? limit,
    bool? hasMore,
  }) {
    return ServerEventInterestedPage(
      users: users ?? this.users,
      total: total ?? this.total,
      page: page ?? this.page,
      limit: limit ?? this.limit,
      hasMore: hasMore ?? this.hasMore,
    );
  }

  @override
  List<Object?> get props => [users, total, page, limit, hasMore];
}

class ServerEventToggleInterestResult extends Equatable {
  const ServerEventToggleInterestResult({
    required this.eventId,
    required this.isInterested,
    required this.interestedCount,
  });

  final int eventId;
  final bool isInterested;
  final int interestedCount;

  factory ServerEventToggleInterestResult.fromMap(Map<String, dynamic> map) {
    return ServerEventToggleInterestResult(
      eventId: DataParser.parseInt(map['eventId']) ?? 0,
      isInterested: DataParser.parseBool(map['isInterested']) ?? false,
      interestedCount: DataParser.parseInt(map['interestedCount']) ?? 0,
    );
  }

  @override
  List<Object?> get props => [eventId, isInterested, interestedCount];
}

class ServerEventDetailsResult extends Equatable {
  const ServerEventDetailsResult({
    required this.event,
    required this.canManage,
  });

  final ServerEvent event;
  final bool canManage;

  factory ServerEventDetailsResult.fromMap(Map<String, dynamic> map) {
    final rawEvent = map['event'];
    final eventMap = rawEvent is Map
        ? Map<String, dynamic>.from(rawEvent)
        : map;
    return ServerEventDetailsResult(
      event: ServerEvent.fromMap(eventMap),
      canManage: DataParser.parseBool(map['canManage']) ?? false,
    );
  }

  @override
  List<Object?> get props => [event, canManage];
}
