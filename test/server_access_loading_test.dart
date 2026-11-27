import 'dart:convert';
import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/channel_server.dart';
import 'package:disalive/domain/repositories/channel_server_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/features/channel_server/bloc/channel_server_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Storage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'session';
}

class _Channels implements ChannelServerRepository {
  List<ChannelServer> cache = const [
    ChannelServer(id: 1, serverId: 2, chatId: 3),
  ];
  @override
  List<ChannelServer> getCached(int serverId) => cache;
  @override
  void clear([int? serverId]) => cache = [];
  @override
  Future<Either<Failure, List<ChannelServer>>> get(int serverId) async =>
      const Left(
        EntityBannedFailure(
          'Вы заблокированы на сервере.',
          reason: 'Причина',
          expiresAt: '2026-12-01T00:00:00Z',
        ),
      );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final nested in [true, false]) {
    test('ban details survive HTTP error parsing (nested: $nested)', () async {
      final details = {
        'code': 'BANNED',
        'reason': 'Причина',
        'expiresAt': '2026-12-01T00:00:00Z',
      };
      final client = HttpClientService(
        secureStorage: _Storage(),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'success': false,
              'error': 'Вы заблокированы на сервере.',
              if (nested) 'data': details else ...details,
            }),
            403,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      addTearDown(client.dispose);
      final result = await client.get<List<ChannelServer>>(
        endpoint: 'channelsServer/get.php',
        requireAuth: true,
        fromJson: (_) => [],
      );
      final failure = result.fold(
        (f) => f,
        (_) => throw StateError('Expected ban'),
      );
      expect(failure, isA<EntityBannedFailure>());
      expect((failure as EntityBannedFailure).reason, 'Причина');
      expect(failure.expiresAt, '2026-12-01T00:00:00Z');
    });
  }

  test('ban replaces cached channels with failure', () async {
    final repository = _Channels();
    final bus = WsEventBus();
    final bloc = ChannelServerBloc(repository, bus);
    addTearDown(() async {
      await bloc.close();
      bus.dispose();
    });
    bloc.add(GetServerChannels(2));
    final state =
        await bloc.stream.firstWhere((s) => s is ServerChannelsFailure)
            as ServerChannelsFailure;
    expect(state.error, isA<EntityBannedFailure>());
    expect(repository.getCached(2), isEmpty);
  });
}
