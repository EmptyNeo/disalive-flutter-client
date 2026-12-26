import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:disalive/data/repositories/server_event_repository_impl.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/enums/server_event_location_type.dart';
import 'package:disalive/domain/enums/server_event_recurrence.dart';
import 'package:disalive/domain/enums/server_event_status.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/permissions.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/models/server_event.dart';
import 'package:disalive/domain/models/upload_file.dart';
import 'package:disalive/domain/repositories/server_event_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/presentation/features/role_members/role_permission_meta.dart';
import 'package:disalive/presentation/features/server/server_action_permissions.dart';
import 'package:disalive/presentation/features/server_events/bloc/server_events_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSecureStorage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'test_session_key';
}

Map<String, dynamic> _sampleEventMap({
  int id = 10,
  int serverId = 5,
  String status = 'scheduled',
  String locationType = 'voice',
  int? channelId = 66,
  String? channelName = 'Общий голосовой',
  String? locationText,
  String title = 'Турнир :fire:',
  String? description = 'Описание\nhttps://disalive.ru',
  String startsAt = '2026-12-20 18:00:00',
  String? endsAt = '2026-12-20 20:00:00',
  String recurrence = 'weekly',
  String? coverPath = 'uploads/banners/cover.png',
  int interestedCount = 5,
  dynamic isInterested = 1,
}) {
  return {
    'id': '$id',
    'serverId': '$serverId',
    'serverName': 'Тестовый сервер',
    'serverAvatar': 'uploads/servers/5.png',
    'creatorId': '42',
    'creator': {
      'id': 42,
      'username': 'neo',
      'displayName': 'Neo',
      'pathImage': 'uploads/users/42.png',
    },
    'locationType': locationType,
    'channelId': channelId,
    'channelName': channelName,
    'channelChatId': 120,
    'locationText': locationText,
    'title': title,
    'description': description,
    'startsAt': startsAt,
    'endsAt': endsAt,
    'recurrence': recurrence,
    'coverPath': coverPath,
    'status': status,
    'interestedCount': '$interestedCount',
    'isInterested': isInterested,
    'createdAt': '2026-12-19 12:00:00',
  };
}

class _StubServerEventRepository implements ServerEventRepository {
  final Map<int, ServerEventsPage> _cache = {};
  Future<Either<Failure, ServerEventsPage>> Function(
    int serverId,
    int page,
    int limit,
  )?
  onList;
  Future<Either<Failure, ServerEventToggleInterestResult>> Function(
    int eventId,
    bool? interested,
  )?
  onToggle;
  Future<Either<Failure, ServerEvent>> Function(int eventId)? onStart;
  Future<Either<Failure, ServerEvent>> Function(int eventId)? onEnd;
  Future<Either<Failure, ServerEvent>> Function(int eventId)? onCancel;

  @override
  ServerEventsPage? getCached(int serverId) => _cache[serverId];

  @override
  void clearCache([int? serverId]) {
    if (serverId == null) {
      _cache.clear();
    } else {
      _cache.remove(serverId);
    }
  }

  @override
  Future<Either<Failure, ServerEventsPage>> list({
    required int serverId,
    int page = 1,
    int limit = 15,
  }) async {
    final result = await onList!(serverId, page, limit);
    result.fold((_) {}, (data) {
      if (page == 1) _cache[serverId] = data;
    });
    return result;
  }

  @override
  Future<Either<Failure, ServerEventDetailsResult>> get(int eventId) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, ServerEventInterestedPage>> getInterested({
    required int eventId,
    int page = 1,
    int limit = 20,
  }) => throw UnimplementedError();

  @override
  Future<Either<Failure, ServerEventToggleInterestResult>> toggleInterest({
    required int eventId,
    bool? interested,
  }) => onToggle!(eventId, interested);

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
  }) => throw UnimplementedError();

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
  }) => throw UnimplementedError();

  @override
  Future<Either<Failure, ServerEvent>> start(int eventId) => onStart!(eventId);

  @override
  Future<Either<Failure, ServerEvent>> end(int eventId) => onEnd!(eventId);

  @override
  Future<Either<Failure, ServerEvent>> cancel(int eventId) =>
      onCancel!(eventId);
}

void main() {
  group('ServerEvent models & permissions', () {
    test(
      'parses numeric strings, bool/int, relative image URLs and enums',
      () {
        final event = ServerEvent.fromMap(_sampleEventMap());

        expect(event.id, 10);
        expect(event.serverId, 5);
        expect(event.creatorId, 42);
        expect(event.creator?.username, 'neo');
        expect(event.locationType, ServerEventLocationType.voice);
        expect(event.channelId, 66);
        expect(event.channelName, 'Общий голосовой');
        expect(event.recurrence, ServerEventRecurrence.weekly);
        expect(event.recurrence.label, 'Еженедельно');
        expect(event.status, ServerEventStatus.scheduled);
        expect(event.interestedCount, 5);
        expect(event.isInterested, isTrue);
        expect(event.serverAvatar, 'https://disalive.ru/uploads/servers/5.png');
        expect(
          event.coverPath,
          'https://disalive.ru/uploads/banners/cover.png',
        );
        expect(event.startsAt, DateTime(2026, 12, 20, 18, 0, 0));
        expect(event.endsAt, DateTime(2026, 12, 20, 20, 0, 0));
        expect(event.shareUrl, 'https://disalive.ru/app/?event=10');
        expect(event.locationDisplay, 'Общий голосовой');
      },
    );

    test('recurrence Russian labels cover all 6 values', () {
      expect(
        ServerEventRecurrence.values.map((e) => e.label).toList(),
        [
          'Не повторяется',
          'Ежедневно',
          'Еженедельно',
          'Раз в две недели',
          'Ежемесячно',
          'Ежегодно',
        ],
      );
    });

    test(
      'manageEvents permission is registered in role metadata and ServerActionPermissions',
      () {
        final serverMeta = rolePermissionsFor(EntityType.server);
        expect(
          serverMeta.any((m) => m.key == ServerPermissions.manageEvents),
          isTrue,
        );

        const withManageEvents = Server(
          id: 1,
          name: 'S',
          permissions: {ServerPermissions.manageEvents: true},
        );
        expect(
          ServerActionPermissions.fromServer(withManageEvents).canManageEvents,
          isTrue,
        );

        const withManageServer = Server(
          id: 2,
          name: 'S2',
          permissions: {ServerPermissions.manageServer: true},
        );
        expect(
          ServerActionPermissions.fromServer(withManageServer).canManageEvents,
          isTrue,
        );

        const regularMember = Server(
          id: 3,
          name: 'S3',
          permissions: {},
        );
        expect(
          ServerActionPermissions.fromServer(regularMember).canManageEvents,
          isFalse,
        );
      },
    );
  });

  group('ServerEventRepositoryImpl', () {
    test(
      'supports list & interested pagination, toggleInterest 1/0, multipart create/update, deleteCover, status changes and cache sync',
      () async {
        final recordedActions = <String>[];
        String? lastToggleInterestedParam;
        bool sawMultipartCreate = false;
        String? lastDeleteCoverParam;
        var failNextCancel = false;

        http.Response jsonResponse(Map<String, dynamic> payload, [int status = 200]) =>
            http.Response.bytes(
              utf8.encode(jsonEncode(payload)),
              status,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );

        final mockClient = MockClient((request) async {
          expect(request.url.path.endsWith('servers/events.php'), isTrue);

          final isMultipart =
              request.headers['content-type']?.startsWith(
                'multipart/form-data',
              ) ==
              true;
          if (isMultipart) {
            final bodyStr = latin1.decode(request.bodyBytes);
            if (bodyStr.contains('name="action"\r\n\r\ncreate')) {
              recordedActions.add('create_multipart');
              sawMultipartCreate = bodyStr.contains('name="cover"');
              return jsonResponse({
                'success': true,
                'data': {
                  'event': _sampleEventMap(
                    id: 12,
                    title: 'С обложкой',
                    startsAt: '2026-12-22 18:00:00',
                  ),
                },
              });
            }
          }

          final body = Map<String, String>.from(request.bodyFields);
          final action = body['action'] ?? '';
          recordedActions.add(action);

          switch (action) {
            case 'list':
              final page = int.parse(body['page'] ?? '1');
              if (page == 1) {
                return jsonResponse({
                  'success': true,
                  'data': {
                    'events': [_sampleEventMap(id: 10)],
                    'total': 2,
                    'activeCount': 0,
                    'activeEvent': null,
                    'page': 1,
                    'limit': 1,
                    'hasMore': true,
                    'canManage': true,
                  },
                });
              }
              return jsonResponse({
                'success': true,
                'data': {
                  'events': [_sampleEventMap(id: 11, title: 'Второе')],
                  'total': 2,
                  'activeCount': 0,
                  'activeEvent': null,
                  'page': 2,
                  'limit': 1,
                  'hasMore': false,
                  'canManage': true,
                },
              });

            case 'interested':
              final page = int.parse(body['page'] ?? '1');
              return jsonResponse({
                'success': true,
                'data': {
                  'users': [
                    {
                      'id': page == 1 ? 101 : 102,
                      'username': 'user_$page',
                      'displayName': 'User $page',
                    },
                  ],
                  'total': 2,
                  'page': page,
                  'limit': 1,
                  'hasMore': page == 1,
                },
              });

            case 'toggleInterest':
              lastToggleInterestedParam = body['interested'];
              final nowInterested = body['interested'] == '1';
              return jsonResponse({
                'success': true,
                'data': {
                  'eventId': 10,
                  'isInterested': nowInterested,
                  'interestedCount': nowInterested ? 6 : 4,
                },
              });

            case 'update':
              lastDeleteCoverParam = body['deleteCover'];
              return jsonResponse({
                'success': true,
                'data': {
                  'event': _sampleEventMap(
                    id: 10,
                    title: 'Обновлённый турнир',
                    coverPath: null,
                  ),
                },
              });

            case 'start':
              return jsonResponse({
                'success': true,
                'data': {
                  'event': _sampleEventMap(id: 10, status: 'active'),
                },
              });

            case 'end':
              return jsonResponse({
                'success': true,
                'data': {
                  'event': _sampleEventMap(
                    id: 10,
                    status: 'scheduled',
                    startsAt: '2026-12-27 18:00:00',
                  ),
                },
              });

            case 'cancel':
              if (failNextCancel) {
                return jsonResponse(
                  {'success': false, 'error': 'Ошибка сервера'},
                  500,
                );
              }
              return jsonResponse({
                'success': true,
                'data': {
                  'event': _sampleEventMap(id: 10, status: 'canceled'),
                },
              });
          }

          return jsonResponse({'success': false}, 400);
        });

        final httpClient = HttpClientService(
          client: mockClient,
          secureStorage: _FakeSecureStorage(),
        );
        final repo = ServerEventRepositoryImpl(httpClient);

        // 1. Page 1 list caches result
        final page1 = (await repo.list(
          serverId: 5,
          page: 1,
          limit: 1,
        )).getOrElse(() => throw StateError('expected right'));
        expect(page1.events.length, 1);
        expect(page1.hasMore, isTrue);
        expect(repo.getCached(5)?.events.first.id, 10);

        // 2. Page 2 list does not overwrite page 1 cache
        final page2 = (await repo.list(
          serverId: 5,
          page: 2,
          limit: 1,
        )).getOrElse(() => throw StateError('expected right'));
        expect(page2.events.first.id, 11);
        expect(page2.hasMore, isFalse);
        expect(repo.getCached(5)?.events.first.id, 10);

        // 3. Interested pagination
        final intPage1 = (await repo.getInterested(
          eventId: 10,
          page: 1,
          limit: 1,
        )).getOrElse(() => throw StateError('expected right'));
        expect(intPage1.users.first.username, 'user_1');
        expect(intPage1.hasMore, isTrue);

        final intPage2 = (await repo.getInterested(
          eventId: 10,
          page: 2,
          limit: 1,
        )).getOrElse(() => throw StateError('expected right'));
        expect(intPage2.users.first.username, 'user_2');
        expect(intPage2.hasMore, isFalse);

        // 4. toggleInterest sends '0' / '1' as string and syncs cache
        await repo.toggleInterest(eventId: 10, interested: false);
        expect(lastToggleInterestedParam, '0');
        expect(repo.getCached(5)?.events.first.isInterested, isFalse);
        expect(repo.getCached(5)?.events.first.interestedCount, 4);

        await repo.toggleInterest(eventId: 10, interested: true);
        expect(lastToggleInterestedParam, '1');
        expect(repo.getCached(5)?.events.first.isInterested, isTrue);
        expect(repo.getCached(5)?.events.first.interestedCount, 6);

        // 5. create with multipart cover updates cache
        final fakeCover = UploadFile.fromBytes(
          Uint8List.fromList([137, 80, 78, 71]),
          name: 'cover.png',
          mimeType: 'image/png',
        );
        final created = (await repo.create(
          serverId: 5,
          locationType: ServerEventLocationType.voice,
          channelId: 66,
          title: 'С обложкой',
          startsAt: DateTime(2026, 12, 22, 18, 0),
          cover: fakeCover,
        )).getOrElse(() => throw StateError('expected right'));
        expect(sawMultipartCreate, isTrue);
        expect(created.id, 12);
        expect(repo.getCached(5)?.events.any((e) => e.id == 12), isTrue);

        // 6. update with deleteCover sends '1' and updates cache
        final updated = (await repo.update(
          eventId: 10,
          title: 'Обновлённый турнир',
          deleteCover: true,
        )).getOrElse(() => throw StateError('expected right'));
        expect(lastDeleteCoverParam, '1');
        expect(updated.coverPath, isNull);
        expect(
          repo.getCached(5)?.events.firstWhere((e) => e.id == 10).title,
          'Обновлённый турнир',
        );

        // 7. start -> activeEvent populated; end recurring -> rescheduled to scheduled
        await repo.start(10);
        expect(repo.getCached(5)?.activeEvent?.id, 10);
        expect(repo.getCached(5)?.activeCount, 1);

        await repo.end(10);
        expect(repo.getCached(5)?.activeEvent, isNull);
        expect(
          repo.getCached(5)?.events.firstWhere((e) => e.id == 10).status,
          ServerEventStatus.scheduled,
        );

        // 8. cancel error preserves cache; success removes from cache
        failNextCancel = true;
        final failedCancel = await repo.cancel(10);
        expect(failedCancel.isLeft(), isTrue);
        expect(repo.getCached(5)?.events.any((e) => e.id == 10), isTrue);

        failNextCancel = false;
        final okCancel = await repo.cancel(10);
        expect(okCancel.isRight(), isTrue);
        expect(repo.getCached(5)?.events.any((e) => e.id == 10), isFalse);
        expect(recordedActions, contains('create_multipart'));
      },
    );
  });

  group('ServerEventsBloc', () {
    test(
      'ignores stale responses when switching servers and persists dismissed banners',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        final server1Completer = Completer<Either<Failure, ServerEventsPage>>();
        final server2Completer = Completer<Either<Failure, ServerEventsPage>>();

        final repo = _StubServerEventRepository()
          ..onList = (serverId, page, limit) {
            if (serverId == 1) return server1Completer.future;
            if (serverId == 2 && page == 1) return server2Completer.future;
            return Future.value(
              Right(
                ServerEventsPage(
                  events: [
                    ServerEvent.fromMap(
                      _sampleEventMap(id: 202, serverId: 2, title: 'Страница 2'),
                    ),
                  ],
                  total: 2,
                  activeCount: 1,
                  activeEvent: null,
                  page: 2,
                  limit: 15,
                  hasMore: false,
                  canManage: true,
                ),
              ),
            );
          }
          ..onToggle = (eventId, interested) async => Right(
            ServerEventToggleInterestResult(
              eventId: eventId,
              isInterested: false,
              interestedCount: 4,
            ),
          );

        final bloc = ServerEventsBloc(repo, sharedPreferences: prefs);

        bloc.add(const LoadServerEvents(1));
        bloc.add(const LoadServerEvents(2));

        final activeEvent2 = ServerEvent.fromMap(
          _sampleEventMap(id: 201, serverId: 2, status: 'active'),
        );
        server2Completer.complete(
          Right(
            ServerEventsPage(
              events: [activeEvent2],
              total: 2,
              activeCount: 1,
              activeEvent: activeEvent2,
              page: 1,
              limit: 15,
              hasMore: true,
              canManage: true,
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Now resolve stale server 1 response — must be ignored!
        server1Completer.complete(
          Right(
            ServerEventsPage(
              events: [ServerEvent.fromMap(_sampleEventMap(id: 101, serverId: 1))],
              total: 1,
              activeCount: 0,
              activeEvent: null,
              page: 1,
              limit: 15,
              hasMore: false,
              canManage: false,
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(bloc.state.serverId, 2);
        expect(bloc.state.events.length, 1);
        expect(bloc.state.events.first.id, 201);
        expect(bloc.state.visibleActiveBanner?.id, 201);

        // LoadMoreServerEvents appends page 2
        bloc.add(const LoadMoreServerEvents(2));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bloc.state.events.map((e) => e.id).toList(), [201, 202]);
        expect(bloc.state.hasMore, isFalse);

        // ToggleEventInterest updates list and activeEvent
        bloc.add(const ToggleEventInterest(201));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bloc.state.events.first.isInterested, isFalse);
        expect(bloc.state.events.first.interestedCount, 4);

        // DismissActiveEventBanner hides banner and persists to SharedPreferences
        bloc.add(const DismissActiveEventBanner(201));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bloc.state.visibleActiveBanner, isNull);
        expect(
          prefs.getStringList(ServerEventsBloc.dismissedBannersPrefsKey),
          contains('201'),
        );

        await bloc.close();
      },
    );
  });
}
