import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:disalive/data/repositories/connections_repository_impl.dart';
import 'package:disalive/domain/enums/connection_platform.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/connection_platform_info.dart';
import 'package:disalive/domain/models/connections_list_result.dart';
import 'package:disalive/domain/models/user_connection.dart';
import 'package:disalive/domain/repositories/connections_repository.dart';
import 'package:disalive/domain/services/app_deep_link.dart';
import 'package:disalive/domain/services/connections_oauth_bus.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/presentation/features/connections/bloc/connections_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeSecureStorage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'test_session_key';
}

class _DelayedFakeConnectionsRepository implements ConnectionsRepository {
  final Map<int?, Completer<Either<Failure, ConnectionsListResult>>>
  loadCompleters = {};

  Either<Failure, ConnectionsListResult> defaultLoadResult = const Right(
    ConnectionsListResult(),
  );
  Either<Failure, ConnectionAuthorizeResult> authorizeResult = const Right(
    ConnectionAuthorizeResult(
      authorizeUrl: 'https://oauth.example.com/auth',
      state: 'abc',
      platform: 'github',
      authType: 'oauth2',
    ),
  );
  Either<Failure, UserConnection>? updateResult;
  Either<Failure, int> deleteResult = const Right(1);

  int loadCalls = 0;
  int clearCacheCalls = 0;

  @override
  Future<Either<Failure, ConnectionsListResult>> getConnections({
    int? userId,
    bool forceRefresh = false,
  }) {
    loadCalls++;
    final completer = loadCompleters[userId];
    if (completer != null) return completer.future;
    return Future.value(defaultLoadResult);
  }

  @override
  Future<Either<Failure, ConnectionAuthorizeResult>> authorizeConnection(
    String platform,
  ) async => authorizeResult;

  @override
  Future<Either<Failure, UserConnection>> updateConnectionVisibility({
    required int id,
    required bool showOnProfile,
  }) async {
    return updateResult ??
        Right(
          UserConnection(
            id: id,
            userId: 42,
            platform: 'github',
            handle: 'EmptyNeo',
            showOnProfile: showOnProfile,
          ),
        );
  }

  @override
  Future<Either<Failure, int>> deleteConnection(int id) async => deleteResult;

  @override
  List<UserConnection>? getCachedConnections({int? userId}) => null;

  @override
  List<ConnectionPlatformInfo>? getCachedPlatforms() => null;

  @override
  void clearCache({int? userId}) {
    clearCacheCalls++;
  }
}

void main() {
  group('UserConnection & ConnectionPlatform', () {
    test('parses numeric strings, booleans, and unknown platform fallback', () {
      final conn = UserConnection.fromMap({
        'id': '12',
        'userId': '42',
        'platform': 'github',
        'platformLabel': 'GitHub',
        'externalId': '999',
        'handle': 'EmptyNeo',
        'displayName': '',
        'profileUrl': 'https://github.com/EmptyNeo',
        'showOnProfile': '0',
        'isVerified': 1,
        'createdAt': '2026-12-16 15:40:00',
        'updatedAt': '2026-12-16 15:40:00',
      });

      expect(conn.id, 12);
      expect(conn.userId, 42);
      expect(conn.platformType, ConnectionPlatform.github);
      expect(conn.effectiveName, 'EmptyNeo');
      expect(conn.showOnProfile, isFalse);
      expect(conn.isVerified, isTrue);
      expect(conn.hasProfileUrl, isTrue);

      final unknown = UserConnection.fromMap({
        'id': 3,
        'userId': 42,
        'platform': 'future_service',
        'platformLabel': 'Future Service',
        'showOnProfile': '1',
      });
      expect(unknown.platformType, ConnectionPlatform.unknown);
      expect(unknown.effectivePlatformLabel, 'Future Service');
      expect(unknown.showOnProfile, isTrue);
      expect(ConnectionPlatform.supported.length, 16);
    });
  });

  group('AppDeepLink connections callback', () {
    test('parses disalive://connections/callback with status, platform and utf8 message', () {
      final uri = Uri.parse(
        'disalive://connections/callback?status=ok&platform=github&message=%D0%90%D0%BA%D0%BA%D0%B0%D1%83%D0%BD%D1%82%20%D0%BF%D0%BE%D0%B4%D0%BA%D0%BB%D1%8E%D1%87%D1%91%D0%BD',
      );
      final target = AppDeepLink.parseUri(uri);
      expect(target, isA<ConnectionCallbackDeepLinkTarget>());
      final cb = target! as ConnectionCallbackDeepLinkTarget;
      expect(cb.isSuccess, isTrue);
      expect(cb.status, 'ok');
      expect(cb.platform, 'github');
      expect(cb.message, 'Аккаунт подключён');

      final errUri = Uri.parse(
        'disalive://connections/callback?status=error&platform=twitch&message=OAuth%20cancelled',
      );
      final errTarget =
          AppDeepLink.parseUri(errUri)! as ConnectionCallbackDeepLinkTarget;
      expect(errTarget.isSuccess, isFalse);
      expect(errTarget.status, 'error');
      expect(errTarget.platform, 'twitch');
      expect(errTarget.message, 'OAuth cancelled');

      expect(
        AppDeepLink.parseUri(Uri.parse('disalive://connections/other')),
        isNull,
      );
    });
  });

  group('ConnectionsRepositoryImpl', () {
    test('handles get.php, authorize.php, update.php (1/0), delete.php and caching', () async {
      final recordedBodies = <String, Map<String, String>>{};
      var shouldFailUpdate = false;

      final mockClient = MockClient((request) async {
        final path = request.url.path;
        final body = request.bodyFields;
        recordedBodies[path] = Map<String, String>.from(body);

        if (path.endsWith('connections/get.php')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'connections': [
                  {
                    'id': 1,
                    'userId': 42,
                    'platform': 'github',
                    'platformLabel': 'GitHub',
                    'handle': 'EmptyNeo',
                    'displayName': 'EmptyNeo',
                    'profileUrl': 'https://github.com/EmptyNeo',
                    'showOnProfile': true,
                    'isVerified': true,
                  },
                ],
                'platforms': [
                  {
                    'platform': 'github',
                    'label': 'GitHub',
                    'authType': 'oauth2',
                    'configured': true,
                  },
                  {
                    'platform': 'twitch',
                    'label': 'Twitch',
                    'authType': 'oauth2',
                    'configured': false,
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (path.endsWith('connections/authorize.php')) {
          if (body['platform'] == 'twitch') {
            return http.Response(
              jsonEncode({
                'success': false,
                'message': 'Платформа Twitch пока не настроена на сервере',
              }),
              503,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'authorizeUrl': 'https://github.com/login/oauth/authorize?state=xyz',
                'state': 'xyz',
                'platform': 'github',
                'authType': 'oauth2',
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (path.endsWith('connections/update.php')) {
          if (shouldFailUpdate) {
            return http.Response(
              jsonEncode({'success': false, 'error': 'Ошибка сервера'}),
              500,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'connection': {
                  'id': 1,
                  'userId': 42,
                  'platform': 'github',
                  'platformLabel': 'GitHub',
                  'handle': 'EmptyNeo',
                  'displayName': 'EmptyNeo',
                  'showOnProfile': body['showOnProfile'] == '1',
                  'isVerified': true,
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (path.endsWith('connections/delete.php')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'id': 1},
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        return http.Response('Not found', 404);
      });

      final httpService = HttpClientService(
        client: mockClient,
        secureStorage: _FakeSecureStorage(),
      );
      final repo = ConnectionsRepositoryImpl(httpService);

      // 1. get.php
      final getRes = await repo.getConnections();
      expect(getRes.isRight(), isTrue);
      final listData = getRes.getOrElse(() => const ConnectionsListResult());
      expect(listData.connections.length, 1);
      expect(listData.platforms.length, 2);
      expect(listData.platforms[1].configured, isFalse);
      expect(repo.getCachedConnections()?.length, 1);

      // 2. authorize.php sends returnTarget=mobile
      final authOk = await repo.authorizeConnection('github');
      expect(authOk.isRight(), isTrue);
      final authBody = recordedBodies.entries
          .firstWhere((e) => e.key.endsWith('connections/authorize.php'))
          .value;
      expect(authBody['platform'], 'github');
      expect(authBody['returnTarget'], 'mobile');

      // 3. authorize.php HTTP 503 with message
      final auth503 = await repo.authorizeConnection('twitch');
      expect(auth503.isLeft(), isTrue);
      auth503.fold(
        (l) => expect(l.message, contains('не настроена')),
        (_) => fail('Expected failure'),
      );

      // 4. update.php sends '0' / '1' and updates cache
      final updFalse = await repo.updateConnectionVisibility(
        id: 1,
        showOnProfile: false,
      );
      expect(updFalse.isRight(), isTrue);
      final updBodyFalse = recordedBodies.entries
          .firstWhere((e) => e.key.endsWith('connections/update.php'))
          .value;
      expect(updBodyFalse['id'], '1');
      expect(updBodyFalse['showOnProfile'], '0');
      expect(repo.getCachedConnections()!.first.showOnProfile, isFalse);

      final updTrue = await repo.updateConnectionVisibility(
        id: 1,
        showOnProfile: true,
      );
      expect(updTrue.isRight(), isTrue);
      final updBodyTrue = recordedBodies.entries
          .firstWhere((e) => e.key.endsWith('connections/update.php'))
          .value;
      expect(updBodyTrue['showOnProfile'], '1');
      expect(repo.getCachedConnections()!.first.showOnProfile, isTrue);

      // Failed update preserves cache
      shouldFailUpdate = true;
      final updFail = await repo.updateConnectionVisibility(
        id: 1,
        showOnProfile: false,
      );
      expect(updFail.isLeft(), isTrue);
      expect(repo.getCachedConnections()!.first.showOnProfile, isTrue);

      // 5. delete.php removes from cache
      final delRes = await repo.deleteConnection(1);
      expect(delRes.isRight(), isTrue);
      expect(repo.getCachedConnections(), isEmpty);
    });
  });

  group('ConnectionsBloc', () {
    test('ignores stale LoadConnections response when userId changes', () async {
      final repo = _DelayedFakeConnectionsRepository();
      final completer1 = Completer<Either<Failure, ConnectionsListResult>>();
      final completer2 = Completer<Either<Failure, ConnectionsListResult>>();
      repo.loadCompleters[1] = completer1;
      repo.loadCompleters[2] = completer2;

      final bloc = ConnectionsBloc(repo, listenToOAuthCallbacks: false);
      addTearDown(bloc.close);

      bloc.add(const LoadConnections(userId: 1));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const LoadConnections(userId: 2));
      await Future<void>.delayed(Duration.zero);

      // User 2 finishes first
      completer2.complete(
        const Right(
          ConnectionsListResult(
            connections: [
              UserConnection(
                id: 20,
                userId: 2,
                platform: 'steam',
                displayName: 'UserTwo',
              ),
            ],
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state.userId, 2);
      expect(bloc.state.connections.single.id, 20);

      // Stale User 1 finishes later -> must be ignored
      completer1.complete(
        const Right(
          ConnectionsListResult(
            connections: [
              UserConnection(
                id: 10,
                userId: 1,
                platform: 'github',
                displayName: 'UserOne',
              ),
            ],
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state.userId, 2);
      expect(bloc.state.connections.single.id, 20);
    });

    test('handles StartConnectionOAuth, OAuthBus callback, toggle rollback and delete', () async {
      final repo = _DelayedFakeConnectionsRepository();
      final bus = ConnectionsOAuthBus();
      addTearDown(bus.dispose);

      const initialConn = UserConnection(
        id: 1,
        userId: 42,
        platform: 'github',
        handle: 'EmptyNeo',
        showOnProfile: true,
      );
      repo.defaultLoadResult = const Right(
        ConnectionsListResult(connections: [initialConn]),
      );

      final bloc = ConnectionsBloc(repo, oauthBus: bus);
      addTearDown(bloc.close);

      bloc.add(const LoadConnections());
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(bloc.state.connections.length, 1);

      // Start OAuth
      bloc.add(const StartConnectionOAuth('github'));
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(bloc.state.authorizeUrl, 'https://oauth.example.com/auth');
      expect(bloc.state.authorizeNonce, 1);

      // OAuth callback via bus reloads connections and emits toast
      final loadsBefore = repo.loadCalls;
      bus.emit(
        const ConnectionCallbackDeepLinkTarget(
          status: 'ok',
          platform: 'github',
          message: 'GitHub подключён',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.toastMessage, 'GitHub подключён');
      expect(bloc.state.toastIsError, isFalse);
      expect(repo.clearCacheCalls, 1);
      expect(repo.loadCalls, greaterThan(loadsBefore));

      // Toggle visibility rollback on failure
      repo.updateResult = Left(ServerFailure('Ошибка сохранения'));
      bloc.add(const ToggleConnectionVisibility(id: 1, showOnProfile: false));
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(bloc.state.connections.first.showOnProfile, isTrue);
      expect(bloc.state.toastIsError, isTrue);

      // Delete removes item
      bloc.add(const DeleteConnection(1));
      await Future<void>.delayed(const Duration(milliseconds: 15));
      expect(bloc.state.connections, isEmpty);
      expect(bloc.state.toastMessage, 'Аккаунт отвязан');
    });
  });
}
