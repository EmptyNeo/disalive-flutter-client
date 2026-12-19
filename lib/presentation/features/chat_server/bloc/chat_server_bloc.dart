import 'dart:async';
import 'package:bloc/bloc.dart';
import 'package:disalive/domain/enums/ui/ws_connection_status.dart';
import 'package:disalive/domain/repositories/chat_server_repository.dart';
import 'package:flutter/cupertino.dart';

part 'chat_server_event.dart';

part 'chat_server_state.dart';

class ChatServerBloc extends Bloc<ChatServerEvent, ChatServerState>
    with WidgetsBindingObserver {
  final ChatServerRepository _chatServerRepository;
  final Duration backgroundDisconnectDelay;

  bool _wasConnectedBeforeBackground = false;
  Timer? _backgroundDisconnectTimer;
  int _resyncNonce = 0;
  bool _pendingResync = false;
  DateTime? _lastResyncTriggeredAt;
  late final StreamSubscription<WsConnectionStatus> _statusSubscription;
  late final StreamSubscription<void> _resyncSubscription;

  static const Duration _resyncThrottle = Duration(seconds: 2);

  bool get isConnected => _chatServerRepository.isConnected;

  ChatServerBloc(
    this._chatServerRepository, {
    this.backgroundDisconnectDelay = const Duration(seconds: 12),
  }) : super(ChatServerInitial()) {
    on<ConnectToChatServer>(_onConnect);
    on<DisconnectFromChatServer>(_onDisconnect);
    on<SendChatServerMessage>(_onSend);
    on<SetConnection>(_setConnection);
    on<SetConnected>(_setConnected);
    on<SetDisconnection>(_setDisconnection);
    on<TriggerChatServerResync>(_onTriggerResync);

    WidgetsBinding.instance.addObserver(this);
    _setupSubscription();
  }

  void _setupSubscription() {
    _statusSubscription = _chatServerRepository.connectionStatusStream.listen((
      status,
    ) {
      switch (status) {
        case WsConnectionStatus.connecting:
          add(SetConnection());
          break;
        case WsConnectionStatus.connected:
          add(SetConnected());
          break;
        case WsConnectionStatus.disconnected:
          if (state is! ChatServerDisconnected) {
            add(SetDisconnection());
          }
          break;
      }
    });

    _resyncSubscription = _chatServerRepository.resyncRequiredStream.listen((_) {
      add(TriggerChatServerResync());
    });
  }

  @override
  Future<void> close() {
    WidgetsBinding.instance.removeObserver(this);
    _backgroundDisconnectTimer?.cancel();
    _backgroundDisconnectTimer = null;
    _statusSubscription.cancel();
    _resyncSubscription.cancel();
    _chatServerRepository.disconnect(clearCursor: true);
    return super.close();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Приложение ушло в фон. Не рвём сокет мгновенно — даём короткую паузу
      // на случай быстрого переключения приложений, чтобы не терять события.
      _wasConnectedBeforeBackground =
          isConnected || _wasConnectedBeforeBackground;
      _backgroundDisconnectTimer?.cancel();
      _backgroundDisconnectTimer = Timer(backgroundDisconnectDelay, () {
        _backgroundDisconnectTimer = null;
        if (!isClosed && isConnected) {
          _chatServerRepository.disconnect(clearCursor: false);
        }
      });
    } else if (state == AppLifecycleState.resumed) {
      _backgroundDisconnectTimer?.cancel();
      _backgroundDisconnectTimer = null;
      if (_wasConnectedBeforeBackground && !isConnected) {
        add(ConnectToChatServer());
      }
    }
  }

  Future<void> _onConnect(
    ConnectToChatServer event,
    Emitter<ChatServerState> emit,
  ) async {
    _backgroundDisconnectTimer?.cancel();
    _backgroundDisconnectTimer = null;

    if (_chatServerRepository.isConnected) {
      print("Already connected, skipping ConnectToChatServer.");
      return;
    }

    print("--------- START CONNECT TO CHAT SERVER ------------------");

    final connectResult = await _chatServerRepository.connect();

    if (connectResult.isLeft()) {
      final failure = connectResult.fold((l) => l, (r) => null);
      print('Initial connection failed, will retry: ${failure?.message}');
      return;
    }

    print('Chat server connected successfully');
  }

  void _onDisconnect(
    DisconnectFromChatServer event,
    Emitter<ChatServerState> emit,
  ) {
    _backgroundDisconnectTimer?.cancel();
    _backgroundDisconnectTimer = null;
    _wasConnectedBeforeBackground = false;
    _chatServerRepository.disconnect(clearCursor: event.clearCursor);
    // Состояние Disconnected выставится через стрим автоматически
  }

  void _onSend(SendChatServerMessage event, Emitter<ChatServerState> emit) {
    _chatServerRepository.send(event.data);
  }

  FutureOr<void> _setConnection(
    SetConnection event,
    Emitter<ChatServerState> emit,
  ) {
    emit(ChatServerConnecting());
  }

  FutureOr<void> _setConnected(
    SetConnected event,
    Emitter<ChatServerState> emit,
  ) {
    if (_pendingResync) {
      _pendingResync = false;
      _resyncNonce++;
      _lastResyncTriggeredAt = DateTime.now();
    }
    emit(ChatServerConnected(resyncNonce: _resyncNonce));
  }

  FutureOr<void> _setDisconnection(
    SetDisconnection event,
    Emitter<ChatServerState> emit,
  ) {
    emit(ChatServerDisconnected());
  }

  FutureOr<void> _onTriggerResync(
    TriggerChatServerResync event,
    Emitter<ChatServerState> emit,
  ) {
    final now = DateTime.now();
    if (_lastResyncTriggeredAt != null &&
        now.difference(_lastResyncTriggeredAt!) < _resyncThrottle) {
      return null;
    }

    if (state is ChatServerConnected) {
      _resyncNonce++;
      _lastResyncTriggeredAt = now;
      emit(ChatServerConnected(resyncNonce: _resyncNonce));
    } else {
      _pendingResync = true;
    }
  }
}
