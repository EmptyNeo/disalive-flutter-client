import 'dart:async';
import 'dart:ui';

import 'package:dartz/dartz.dart';
import 'package:disalive/data/repositories/chat_server_repository_impl.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/enums/ui/ws_connection_status.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/ws/ws_event.dart';
import 'package:disalive/domain/repositories/chat_server_repository.dart';
import 'package:disalive/domain/repositories/ws_repository.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/features/chat_server/bloc/chat_server_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeWsRepository implements WsRepository {
  @override
  Future<Either<Failure, String>> getToken() async => const Right('token');
}

class _FakeChatServerRepository implements ChatServerRepository {
  final _statusController = StreamController<WsConnectionStatus>.broadcast();
  final _resyncController = StreamController<void>.broadcast();

  bool _connected = false;
  int connectCalls = 0;
  int disconnectCalls = 0;
  bool? lastClearCursor;
  String? _lastEventId;

  @override
  bool get isConnected => _connected;

  @override
  String? get lastEventId => _lastEventId;

  @override
  Stream<WsConnectionStatus> get connectionStatusStream =>
      _statusController.stream;

  @override
  Stream<void> get resyncRequiredStream => _resyncController.stream;

  @override
  Future<Either<Failure, void>> connect() async {
    connectCalls++;
    _statusController.add(WsConnectionStatus.connecting);
    _connected = true;
    _statusController.add(WsConnectionStatus.connected);
    return const Right(null);
  }

  @override
  void disconnect({bool clearCursor = false}) {
    disconnectCalls++;
    lastClearCursor = clearCursor;
    _connected = false;
    if (clearCursor) {
      _lastEventId = null;
    }
    _statusController.add(WsConnectionStatus.disconnected);
  }

  @override
  void send(Map<String, dynamic> data) {}

  void emitResyncRequired() {
    _resyncController.add(null);
  }

  void dispose() {
    _statusController.close();
    _resyncController.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ChatServerRepositoryImpl Resume & lastEventId', () {
    late WsEventBus eventBus;
    late ChatServerRepositoryImpl repo;

    setUp(() {
      eventBus = WsEventBus();
      repo = ChatServerRepositoryImpl(eventBus, _FakeWsRepository());
    });

    tearDown(() {
      repo.dispose();
      eventBus.dispose();
    });

    test('tracks lastEventId across Connected, replayed events, and ResumeComplete', () async {
      final received = <WsEvent>[];
      final resyncSignals = <void>[];

      final sub = eventBus.subscribe(
        table: 'Message',
        action: ActionType.create,
        onData: received.add,
      );
      final resyncSub = repo.resyncRequiredStream.listen(resyncSignals.add);

      // 1. Initial Connected
      repo.handleIncomingPayload({
        'nameAction': 'Connected',
        'latestEventId': '1734350000000-0',
        'resumed': false,
        'resyncRequired': false,
        'replayedCount': 0,
      });
      expect(repo.lastEventId, '1734350000000-0');
      await Future<void>.delayed(Duration.zero);
      expect(resyncSignals, isEmpty);

      // 2. Replayed event advances cursor and sets isReplayed = true
      repo.handleIncomingPayload({
        'table': 'Message',
        'nameAction': 'Create',
        'isSelf': false,
        'replayed': true,
        'wsEventId': '1734350000100-0',
        'message': {'id': 10, 'text': 'hello'},
      });
      expect(repo.lastEventId, '1734350000100-0');
      await Future<void>.delayed(Duration.zero);
      expect(received.length, 1);
      expect(received.first.isReplayed, isTrue);
      expect(received.first.wsEventId, '1734350000100-0');

      // 3. Older wsEventId does not roll back cursor
      repo.handleIncomingPayload({
        'table': 'Message',
        'nameAction': 'Create',
        'isSelf': false,
        'wsEventId': '1734350000050-0',
        'message': {'id': 9, 'text': 'older'},
      });
      expect(repo.lastEventId, '1734350000100-0');

      // 4. ResumeComplete updates cursor to latestEventId
      repo.handleIncomingPayload({
        'nameAction': 'ResumeComplete',
        'latestEventId': '1734350000200-1',
        'replayedCount': 1,
      });
      expect(repo.lastEventId, '1734350000200-1');

      // 5. disconnect(clearCursor: false) preserves cursor; clearCursor: true clears it
      repo.disconnect(clearCursor: false);
      expect(repo.lastEventId, '1734350000200-1');

      repo.disconnect(clearCursor: true);
      expect(repo.lastEventId, isNull);

      await sub.cancel();
      await resyncSub.cancel();
    });

    test('emits resyncRequiredStream when Connected has resyncRequired: true', () async {
      var resyncCount = 0;
      final sub = repo.resyncRequiredStream.listen((_) => resyncCount++);

      repo.handleIncomingPayload({
        'nameAction': 'Connected',
        'latestEventId': '1734359999999-0',
        'resumed': false,
        'resyncRequired': true,
        'replayedCount': 0,
      });

      await Future<void>.delayed(Duration.zero);
      expect(resyncCount, 1);
      expect(repo.lastEventId, '1734359999999-0');

      await sub.cancel();
    });
  });

  group('ChatServerBloc delayed background disconnect & resync', () {
    late _FakeChatServerRepository fakeRepo;
    late ChatServerBloc bloc;

    setUp(() {
      fakeRepo = _FakeChatServerRepository();
      bloc = ChatServerBloc(
        fakeRepo,
        backgroundDisconnectDelay: const Duration(milliseconds: 60),
      );
    });

    tearDown(() async {
      await bloc.close();
      fakeRepo.dispose();
    });

    test('does not disconnect on brief pause, disconnects after delay and reconnects on resume', () async {
      bloc.add(ConnectToChatServer());
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(fakeRepo.isConnected, isTrue);
      expect(fakeRepo.connectCalls, 1);

      // Brief pause (< 60ms) -> cancelled on resume, no disconnect
      bloc.didChangeAppLifecycleState(AppLifecycleState.paused);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(fakeRepo.disconnectCalls, 0);
      expect(fakeRepo.isConnected, isTrue);

      // Long pause (> 60ms) -> disconnects without clearing cursor, reconnects on resume
      bloc.didChangeAppLifecycleState(AppLifecycleState.paused);
      await Future<void>.delayed(const Duration(milliseconds: 90));
      expect(fakeRepo.disconnectCalls, 1);
      expect(fakeRepo.lastClearCursor, isFalse);
      expect(fakeRepo.isConnected, isFalse);

      bloc.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(fakeRepo.connectCalls, 2);
      expect(fakeRepo.isConnected, isTrue);
    });

    test('increments resyncNonce on resyncRequiredStream and clears cursor on close', () async {
      bloc.add(ConnectToChatServer());
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(bloc.state, isA<ChatServerConnected>());
      expect((bloc.state as ChatServerConnected).resyncNonce, 0);

      fakeRepo.emitResyncRequired();
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(bloc.state, isA<ChatServerConnected>());
      expect((bloc.state as ChatServerConnected).resyncNonce, 1);

      // Immediate second signal is throttled
      fakeRepo.emitResyncRequired();
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect((bloc.state as ChatServerConnected).resyncNonce, 1);

      await bloc.close();
      expect(fakeRepo.lastClearCursor, isTrue);
    });
  });
}
