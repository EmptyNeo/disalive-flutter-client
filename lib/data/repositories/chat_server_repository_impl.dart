import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/enums/ui/ws_connection_status.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/ws/ws_event.dart';
import 'package:disalive/domain/repositories/chat_server_repository.dart';
import 'package:disalive/domain/repositories/ws_repository.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class ChatServerRepositoryImpl extends ChatServerRepository {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  final WsEventBus _eventBus;
  final WsRepository _wsRepository;

  String? _currentToken;
  String? _lastEventId;
  Timer? _reconnectTimer;
  Timer? _pingTimer;
  int _retryAttempts = 0;
  bool _isManualDisconnect = false;

  DateTime _lastMessageTime = DateTime.now();

  final _statusController = StreamController<WsConnectionStatus>.broadcast();
  final _resyncRequiredController = StreamController<void>.broadcast();

  ChatServerRepositoryImpl(this._eventBus, this._wsRepository);

  @override
  bool get isConnected => _channel != null;

  @override
  String? get lastEventId => _lastEventId;

  @override
  Stream<WsConnectionStatus> get connectionStatusStream =>
      _statusController.stream;

  @override
  Stream<void> get resyncRequiredStream => _resyncRequiredController.stream;

  @override
  Future<Either<Failure, void>> connect() async {
    if (_channel != null) {
      return const Right(null);
    }

    _isManualDisconnect = false;
    _retryAttempts = 0;

    return _attemptConnection();
  }

  Future<Either<Failure, void>> _attemptConnection() async {
    _statusController.add(WsConnectionStatus.connecting);
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pingTimer?.cancel();

    try {
      final tokenResult = await _wsRepository.getToken();

      if (tokenResult.isLeft()) {
        final failure = tokenResult.fold((l) => l, (r) => null);
        print(
          'Не удалось получить wsToken для подключения: ${failure?.message}',
        );
        _statusController.add(WsConnectionStatus.disconnected);
        _channel = null;
        _scheduleReconnect();
        return Left(failure!);
      }

      final freshToken = tokenResult.fold((l) => '', (r) => r);
      _currentToken = freshToken;

      const wsUrl = 'wss://disalive.ru:8081';
      _channel = WebSocketChannel.connect(Uri.parse(wsUrl));

      await _channel!.ready;

      final connectPayload = <String, dynamic>{
        'nameAction': 'Connect',
        'wsToken': freshToken,
        'status': 'online',
        if (_lastEventId != null && _lastEventId!.isNotEmpty)
          'lastEventId': _lastEventId,
      };
      _channel!.sink.add(jsonEncode(connectPayload));

      _setupStreamListener();
      _startPingTimer();

      _statusController.add(WsConnectionStatus.connected);
      return const Right(null);
    } catch (e) {
      _statusController.add(WsConnectionStatus.disconnected);
      _channel = null;
      _scheduleReconnect();
      return Left(ClientFailure(e.toString()));
    }
  }

  void _startPingTimer() {
    _lastMessageTime = DateTime.now();

    _pingTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (_channel == null) {
        timer.cancel();
        return;
      }

      final now = DateTime.now();
      if (now.difference(_lastMessageTime).inSeconds > 90) {
        print(
          'WebSocket silent drop detected (no messages for 90s). Reconnecting...',
        );
        _handleDisconnect();
        return;
      }

      send({'nameAction': 'Ping'});
    });
  }

  void _setupStreamListener() {
    _subscription = _channel!.stream.listen(
      (message) {
        _lastMessageTime = DateTime.now();

        try {
          final data = jsonDecode(message as String);
          if (data is Map<String, dynamic>) {
            _processMessage(data);
          }
        } catch (e) {
          print('Error parsing WebSocket message: $e');
        }
      },
      onError: (error) {
        print('WebSocket error: $error');
        _handleDisconnect();
      },
      onDone: () {
        print('WebSocket connection closed');
        _handleDisconnect();
      },
    );
  }

  void _handleDisconnect() {
    _statusController.add(WsConnectionStatus.disconnected);

    _pingTimer?.cancel();
    _pingTimer = null;

    _channel = null;
    _subscription?.cancel();
    _subscription = null;

    if (!_isManualDisconnect && _currentToken != null) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_isManualDisconnect) return;

    final delaySeconds = (1 << _retryAttempts).clamp(1, 12);
    _retryAttempts++;

    print('Scheduling WebSocket reconnect in $delaySeconds seconds...');

    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      print('Attempting to reconnect WebSocket...');
      _attemptConnection();
    });
  }

  @visibleForTesting
  void handleIncomingPayload(Map<String, dynamic> data) {
    _processMessage(data);
  }

  static int _compareStreamIds(String a, String b) {
    final aParts = a.split('-');
    final bParts = b.split('-');
    if (aParts.length == 2 && bParts.length == 2) {
      final aMs = int.tryParse(aParts[0]);
      final bMs = int.tryParse(bParts[0]);
      final aSeq = int.tryParse(aParts[1]);
      final bSeq = int.tryParse(bParts[1]);
      if (aMs != null && bMs != null && aSeq != null && bSeq != null) {
        final msCmp = aMs.compareTo(bMs);
        return msCmp != 0 ? msCmp : aSeq.compareTo(bSeq);
      }
    }
    return a.compareTo(b);
  }

  void _updateLastEventId(String? candidate) {
    final trimmed = candidate?.trim();
    if (trimmed == null || trimmed.isEmpty) return;
    if (_lastEventId == null || _compareStreamIds(trimmed, _lastEventId!) >= 0) {
      _lastEventId = trimmed;
    }
  }

  void _processMessage(Map<String, dynamic> data) {
    final actionStr = data['nameAction'] as String?;
    final rawEventId = data['wsEventId']?.toString().trim();
    final wsEventId = (rawEventId != null && rawEventId.isNotEmpty)
        ? rawEventId
        : null;
    if (wsEventId != null) {
      _updateLastEventId(wsEventId);
    }

    if (actionStr == 'Connected') {
      final latestEventId = data['latestEventId']?.toString().trim();
      final resumed = data['resumed'] == true || data['resumed'] == 1;
      final resyncRequired =
          data['resyncRequired'] == true || data['resyncRequired'] == 1;
      final replayedCount = data['replayedCount'] is num
          ? (data['replayedCount'] as num).toInt()
          : int.tryParse(data['replayedCount']?.toString() ?? '') ?? 0;

      if (latestEventId != null &&
          latestEventId.isNotEmpty &&
          (!resumed || replayedCount == 0)) {
        _lastEventId = latestEventId;
      }

      if (resyncRequired && !_resyncRequiredController.isClosed) {
        _resyncRequiredController.add(null);
      }
      return;
    }

    if (actionStr == 'ResumeComplete') {
      final latestEventId = data['latestEventId']?.toString().trim();
      _updateLastEventId(latestEventId);
      return;
    }

    final table = data['table'] as String?;
    final isSelf = data['isSelf'] == true || data['isSelf'] == 1;
    final isReplayed = data['replayed'] == true || data['replayed'] == 1;

    if (actionStr == 'Call') {
      _eventBus.dispatch(
        WsEvent(
          table: 'Call',
          action: ActionType.create,
          data: data,
          isSelf: isSelf,
          isReplayed: isReplayed,
          wsEventId: wsEventId,
        ),
      );
      return;
    }
    if (actionStr == 'UpdateTyping') {
      _eventBus.dispatch(
        WsEvent(
          table: 'Typing',
          action: ActionType.update,
          data: data,
          isSelf: isSelf,
          isReplayed: isReplayed,
          wsEventId: wsEventId,
        ),
      );
      return;
    }
    if (table == 'IceCubeEvent') {
      _eventBus.dispatch(
        WsEvent(
          table: 'IceCubeEvent',
          action: ActionType.update,
          data: data,
          isSelf: isSelf,
          isReplayed: isReplayed,
          wsEventId: wsEventId,
        ),
      );
      return;
    }
    final action = ActionType.fromString(actionStr);

    if (table == null || action == null) return;

    _eventBus.dispatch(
      WsEvent(
        table: table,
        action: action,
        data: data,
        isSelf: isSelf,
        isReplayed: isReplayed,
        wsEventId: wsEventId,
      ),
    );
  }

  @override
  void disconnect({bool clearCursor = false}) {
    if (!_statusController.isClosed) {
      _statusController.add(WsConnectionStatus.disconnected);
    }
    _isManualDisconnect = true;

    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;

    _subscription?.cancel();
    _subscription = null;

    _channel?.sink.close();
    _channel = null;

    _currentToken = null;
    if (clearCursor) {
      _lastEventId = null;
    }
  }

  @override
  void send(Map<String, dynamic> data) {
    if (_channel == null) {
      print('WebSocket is not connected');
      return;
    }
    _channel!.sink.add(jsonEncode(data));
  }

  void dispose() {
    disconnect(clearCursor: true);
    _statusController.close();
    _resyncRequiredController.close();
  }
}
