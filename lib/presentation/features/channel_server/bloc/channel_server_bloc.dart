import 'dart:async';
import 'dart:math' as math;

import 'package:disalive/app/di/di.dart';
import 'package:bloc/bloc.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/channel_server.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/ws/ws_event.dart';
import 'package:disalive/domain/repositories/channel_server_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

part 'channel_server_event.dart';
part 'channel_server_state.dart';

class ChannelServerBloc extends Bloc<ChannelServerEvent, ChannelServerState> {
  final ChannelServerRepository _repository;
  final WsEventBus _eventBus;
  StreamSubscription<WsEvent>? _subscription;
  StreamSubscription<WsEvent>? _memberSubscription;
  StreamSubscription<WsEvent>? _messageSubscription;
  StreamSubscription<WsEvent>? _messageDeleteSubscription;
  Timer? _refreshTimer;
  final Map<int, int> _latestMessageIds = {};
  final List<ChannelServerEvent> _changesDuringLoad = [];
  int? _serverId;
  int _loadGeneration = 0;
  bool _isLoading = false;

  ChannelServerBloc(this._repository, this._eventBus)
    : super(ChannelServerInitial()) {
    on<GetServerChannels>(_onGetServerChannels);
    on<ServerChannelUpserted>(_onUpserted);
    on<ServerChannelRemoved>(_onRemoved);
    on<ServerChannelReadUpdated>(_onReadUpdated);
    on<ServerChannelMessageAdded>(_onMessageAdded);
    on<ServerChannelMessageRemoved>(_onMessageRemoved);
    on<SaveServerChannelOrder>(_onSaveOrder);
    setupListeners();
  }

  void setupListeners() {
    _subscription?.cancel();
    _subscription = _eventBus.subscribeToTable(
      table: 'ChannelsServer',
      onData: (event) {
        final rawChannel = event.data['channel'];
        final channelData = rawChannel is Map
            ? Map<String, dynamic>.from(rawChannel)
            : <String, dynamic>{};
        final serverId = DataParser.parseInt(
          event.data['serverId'] ??
              event.data['entityId'] ??
              channelData['serverId'],
        );
        if (serverId == null || serverId != _serverId) return;

        if (event.action == ActionType.create ||
            event.action == ActionType.update) {
          final id = DataParser.parseInt(
            channelData['id'] ?? event.data['channelId'],
          );
          if (id == null || rawChannel is! Map) return;
          channelData['id'] = id;
          channelData['serverId'] = serverId;
          add(ServerChannelUpserted(serverId, channelData));
        } else if (event.action == ActionType.delete) {
          final id = DataParser.parseInt(
            event.data['channelId'] ?? channelData['id'],
          );
          if (id != null) add(ServerChannelRemoved(serverId, id));
        }
      },
    );
    _memberSubscription?.cancel();
    _memberSubscription = _eventBus.subscribe(
      table: 'ChatMembers',
      action: ActionType.update,
      onData: (event) {
        if (event.data['entityType'] != EntityType.server.value) return;
        final serverId = DataParser.parseInt(event.data['entityId']);
        final chatId = DataParser.parseInt(event.data['chatId']);
        final isSelf =
            DataParser.parseBool(event.data['isSelf']) ?? event.isSelf;
        final rawMember = event.data['member'];
        if (serverId == null ||
            serverId != _serverId ||
            chatId == null ||
            rawMember is! Map) {
          return;
        }
        final member = Map<String, dynamic>.from(rawMember);
        final readId = DataParser.parseInt(member['lastIdReadMessage']);
        if (readId == null) return;
        final userId = DataParser.parseInt(
          event.data['userId'] ?? member['userId'] ?? member['fkUser'],
        );
        add(
          ServerChannelReadUpdated(
            serverId,
            chatId,
            readId,
            userId: userId,
            isSelf: isSelf,
            newMessagesCount: DataParser.parseInt(member['newMessagesCount']),
          ),
        );
        if (userId == null || isSelf) _scheduleRefresh();
      },
    );
    _messageSubscription?.cancel();
    _messageSubscription = _eventBus.subscribe(
      table: 'Message',
      action: ActionType.create,
      onData: (event) {
        final rawMessage = event.data['message'];
        if (rawMessage is! Map || _serverId == null) return;
        final message = Map<String, dynamic>.from(rawMessage);
        final chatId = DataParser.parseInt(
          message['chatId'] ?? event.data['chatId'],
        );
        final messageId = DataParser.parseInt(message['id']);
        if (chatId == null || messageId == null) return;
        final channels = _repository.getCached(_serverId!);
        if (!channels.any((channel) => channel.chatId == chatId)) return;
        add(
          ServerChannelMessageAdded(
            _serverId!,
            chatId,
            messageId,
            event.isSelf,
            sentAt: message['time'] as String?,
          ),
        );
      },
    );
    _messageDeleteSubscription?.cancel();
    _messageDeleteSubscription = _eventBus.subscribe(
      table: 'Message',
      action: ActionType.delete,
      onData: (event) {
        final serverId = _serverId;
        final chatId = DataParser.parseInt(event.data['chatId']);
        final messageId = DataParser.parseInt(event.data['messageId']);
        final messageUserId = DataParser.parseInt(event.data['messageUserId']);
        final currentUserId = sl.isRegistered<UserRepository>()
            ? sl<UserRepository>().getCurrentUser()?.id
            : null;
        if (serverId == null ||
            chatId == null ||
            messageId == null ||
            messageUserId == null ||
            currentUserId == null ||
            messageUserId == currentUserId) {
          return;
        }
        if (!_repository.getCached(serverId).any((c) => c.chatId == chatId)) {
          return;
        }
        add(ServerChannelMessageRemoved(serverId, chatId, messageId));
      },
    );
  }

  void _scheduleRefresh() {
    _refreshTimer?.cancel();
    final serverId = _serverId;
    if (serverId == null) return;
    _refreshTimer = Timer(const Duration(milliseconds: 350), () {
      if (!isClosed) add(GetServerChannels(serverId));
    });
  }

  Future<void> _onGetServerChannels(
    GetServerChannels event,
    Emitter<ChannelServerState> emit,
  ) async {
    if (_isLoading && _serverId == event.serverId) return;
    _serverId = event.serverId;
    _isLoading = true;
    final generation = ++_loadGeneration;
    _changesDuringLoad.clear();

    final cached = _repository.getCached(event.serverId);
    if (cached.isNotEmpty) {
      emit(ServerChannelsLoaded(event.serverId, List.unmodifiable(cached)));
    } else {
      emit(ServerChannelsLoading(event.serverId));
    }

    final result = await _repository.get(event.serverId);
    if (generation != _loadGeneration || isClosed) return;
    _isLoading = false;

    result.fold(
      (failure) {
        if (failure is EntityBannedFailure) {
          _repository.clear(event.serverId);
          emit(ServerChannelsFailure(event.serverId, failure));
          return;
        }
        final current = _repository.getCached(event.serverId);
        if (current.isEmpty) {
          emit(ServerChannelsFailure(event.serverId, failure));
        } else {
          emit(
            ServerChannelsLoaded(event.serverId, List.unmodifiable(current)),
          );
        }
      },
      (loaded) {
        final channels = List<ChannelServer>.from(loaded);
        for (final change in _changesDuringLoad) {
          if (change is ServerChannelUpserted) {
            _applyUpsert(channels, change.channelData);
          } else if (change is ServerChannelRemoved) {
            channels.removeWhere((channel) => channel.id == change.id);
          } else if (change is ServerChannelReadUpdated) {
            _applyReadUpdate(channels, change);
          } else if (change is ServerChannelMessageAdded) {
            _applyMessageAdded(channels, change);
          } else if (change is ServerChannelMessageRemoved) {
            _applyMessageRemoved(channels, change);
          }
        }
        _repository.updateCache(event.serverId, channels);
        emit(ServerChannelsLoaded(event.serverId, List.unmodifiable(channels)));
      },
    );
    _changesDuringLoad.clear();
  }

  void _onUpserted(
    ServerChannelUpserted event,
    Emitter<ChannelServerState> emit,
  ) {
    if (event.serverId != _serverId) return;
    if (_isLoading) _changesDuringLoad.add(event);

    final channels = List<ChannelServer>.from(
      _repository.getCached(event.serverId),
    );
    _applyUpsert(channels, event.channelData);
    _repository.updateCache(event.serverId, channels);
    emit(ServerChannelsLoaded(event.serverId, List.unmodifiable(channels)));
  }

  void _applyUpsert(List<ChannelServer> channels, Map<String, dynamic> data) {
    final id = DataParser.parseInt(data['id']);
    if (id == null) return;
    final index = channels.indexWhere((item) => item.id == id);
    final previous = index < 0 ? null : channels[index];
    final channel = ChannelServer.fromMap({
      if (previous != null) ...previous.toMap(),
      ...data,
    });
    if (index < 0) {
      channels.add(channel);
    } else {
      channels[index] = channel;
    }
  }

  void _onRemoved(
    ServerChannelRemoved event,
    Emitter<ChannelServerState> emit,
  ) {
    if (event.serverId != _serverId) return;
    if (_isLoading) _changesDuringLoad.add(event);

    final channels = List<ChannelServer>.from(
      _repository.getCached(event.serverId),
    )..removeWhere((channel) => channel.id == event.id);
    _repository.updateCache(event.serverId, channels);
    emit(ServerChannelsLoaded(event.serverId, List.unmodifiable(channels)));
  }

  Future<void> _onSaveOrder(
    SaveServerChannelOrder event,
    Emitter<ChannelServerState> emit,
  ) async {
    if (event.serverId != _serverId) return;
    final previous = _repository.getCached(event.serverId);
    emit(
      ServerChannelsLoaded(event.serverId, event.channels, savingOrder: true),
    );
    final nextOrder = <int?, int>{};
    final saved = <ChannelServer>[];
    for (final channel in event.channels) {
      final order = nextOrder.update(
        channel.categoryId,
        (value) => value + 1,
        ifAbsent: () => 0,
      );
      saved.add(
        ChannelServer.fromMap({...channel.toMap(), 'sortOrder': order}),
      );
    }
    for (final channel in saved) {
      if (channel.id == null) continue;
      final old = previous.where((item) => item.id == channel.id).firstOrNull;
      if (old != null &&
          old.categoryId == channel.categoryId &&
          old.sortOrder == channel.sortOrder) {
        continue;
      }
      final result = await _repository.updatePosition(
        channel.id!,
        channel.categoryId,
        channel.sortOrder,
      );
      if (isClosed || event.serverId != _serverId) return;
      final failure = result.fold<Failure?>((error) => error, (_) => null);
      if (failure != null) {
        _repository.updateCache(event.serverId, previous);
        emit(
          ServerChannelsLoaded(event.serverId, previous, orderFailure: failure),
        );
        add(GetServerChannels(event.serverId));
        return;
      }
    }
    final latest = _repository.getCached(event.serverId);
    final merged = [
      for (final desired in saved)
        ChannelServer.fromMap({
          ...(latest
                  .where((item) => item.id == desired.id)
                  .firstOrNull
                  ?.toMap() ??
              desired.toMap()),
          'categoryId': desired.categoryId,
          'sortOrder': desired.sortOrder,
        }),
    ];
    _repository.updateCache(event.serverId, merged);
    emit(ServerChannelsLoaded(event.serverId, List.unmodifiable(merged)));
  }

  void _onReadUpdated(
    ServerChannelReadUpdated event,
    Emitter<ChannelServerState> emit,
  ) {
    if (event.serverId != _serverId) return;
    if (_isLoading) _changesDuringLoad.add(event);

    final channels = List<ChannelServer>.from(
      _repository.getCached(event.serverId),
    );
    if (!_applyReadUpdate(channels, event)) return;
    _repository.updateCache(event.serverId, channels);
    emit(ServerChannelsLoaded(event.serverId, List.unmodifiable(channels)));
  }

  void _onMessageAdded(
    ServerChannelMessageAdded event,
    Emitter<ChannelServerState> emit,
  ) {
    if (event.serverId != _serverId) return;
    if (_isLoading) _changesDuringLoad.add(event);
    final channels = List<ChannelServer>.from(
      _repository.getCached(event.serverId),
    );
    if (!_applyMessageAdded(channels, event)) return;
    _repository.updateCache(event.serverId, channels);
    emit(ServerChannelsLoaded(event.serverId, List.unmodifiable(channels)));
  }

  void _onMessageRemoved(
    ServerChannelMessageRemoved event,
    Emitter<ChannelServerState> emit,
  ) {
    if (event.serverId != _serverId) return;
    if (_isLoading) _changesDuringLoad.add(event);
    final channels = List<ChannelServer>.from(
      _repository.getCached(event.serverId),
    );
    if (!_applyMessageRemoved(channels, event)) return;
    _repository.updateCache(event.serverId, channels);
    emit(ServerChannelsLoaded(event.serverId, List.unmodifiable(channels)));
  }

  bool _applyMessageAdded(
    List<ChannelServer> channels,
    ServerChannelMessageAdded event,
  ) {
    final index = channels.indexWhere((item) => item.chatId == event.chatId);
    if (index < 0) return false;
    final lastMessageId = _latestMessageIds[event.chatId] ?? 0;
    if (event.messageId <= lastMessageId) return false;
    _latestMessageIds[event.chatId] = event.messageId;
    final previous = channels[index];
    if (event.isSelf) {
      channels[index] = previous.copyWith(
        slowModeLastSentAt:
            event.sentAt ?? DateTime.now().toUtc().toIso8601String(),
      );
      return true;
    }
    channels[index] = ChannelServer.fromMap({
      ...previous.toMap(),
      'newMessagesCount': previous.newMessagesCount + 1,
    });
    return true;
  }

  bool _applyMessageRemoved(
    List<ChannelServer> channels,
    ServerChannelMessageRemoved event,
  ) {
    final index = channels.indexWhere((item) => item.chatId == event.chatId);
    if (index < 0) return false;
    final previous = channels[index];
    if (event.messageId <= (previous.lastIdReadMessage ?? 0) ||
        previous.newMessagesCount == 0) {
      return false;
    }
    channels[index] = ChannelServer.fromMap({
      ...previous.toMap(),
      'newMessagesCount': previous.newMessagesCount - 1,
    });
    return true;
  }

  bool _applyReadUpdate(
    List<ChannelServer> channels,
    ServerChannelReadUpdated event,
  ) {
    final index = channels.indexWhere((item) => item.chatId == event.chatId);
    if (index < 0) return false;
    final previous = channels[index];
    var members = previous.members;
    var didChange = false;
    if (event.userId != null) {
      final memberIndex = members.indexWhere(
        (member) => member.fkUser == event.userId,
      );
      final previousMemberRead = memberIndex < 0
          ? -1
          : (members[memberIndex].lastIdReadMessage ?? 0);
      if (event.lastIdReadMessage > previousMemberRead) {
        final updatedMember = memberIndex < 0
            ? Member(
                fkUser: event.userId,
                lastIdReadMessage: event.lastIdReadMessage,
                isSelf: event.isSelf,
              )
            : members[memberIndex].copyWith(
                lastIdReadMessage: event.lastIdReadMessage,
                isSelf: event.isSelf,
              );
        members = [...members];
        if (memberIndex < 0) {
          members.add(updatedMember);
        } else {
          members[memberIndex] = updatedMember;
        }
        didChange = true;
      }
    }

    var nextLastRead = previous.lastIdReadMessage;
    var nextUnreadCount = previous.newMessagesCount;
    if (event.isSelf) {
      final currentRead = previous.lastIdReadMessage ?? 0;
      if (event.lastIdReadMessage >= currentRead) {
        final latestMessageId = _latestMessageIds[event.chatId] ?? 0;
        nextUnreadCount =
            event.newMessagesCount ??
            (latestMessageId > 0 && event.lastIdReadMessage >= latestMessageId
                ? 0
                : math.max(
                    0,
                    previous.newMessagesCount -
                        (event.lastIdReadMessage - currentRead),
                  ));
        nextLastRead = event.lastIdReadMessage;
        didChange =
            didChange ||
            nextLastRead != previous.lastIdReadMessage ||
            nextUnreadCount != previous.newMessagesCount;
      }
    }
    if (!didChange) return false;
    channels[index] = ChannelServer.fromMap({
      ...previous.toMap(),
      'lastIdReadMessage': nextLastRead,
      'newMessagesCount': math.max(0, nextUnreadCount),
      'members': members
          .map(
            (member) => {
              'userId': member.fkUser,
              'lastIdReadMessage': member.lastIdReadMessage,
              if (member.isSelf != null) 'isSelf': member.isSelf,
            },
          )
          .toList(),
    });
    return true;
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await _memberSubscription?.cancel();
    await _messageSubscription?.cancel();
    await _messageDeleteSubscription?.cancel();
    _refreshTimer?.cancel();
    _latestMessageIds.clear();
    if (_serverId != null) _repository.clear(_serverId);
    await super.close();
  }
}
