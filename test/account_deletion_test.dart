import 'dart:convert';

import 'package:disalive/data/repositories/account_deletion_repository_impl.dart';
import 'package:disalive/data/repositories/auth_repository_impl.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemorySecureStorage extends SecureStorageService {
  String? _keySession = 'initial_session';

  @override
  Future<String?> getKeySession() async => _keySession;

  @override
  Future<void> saveKeySession(String key) async {
    _keySession = key;
  }

  @override
  Future<void> clearAll() async {
    _keySession = null;
  }
}

http.Response _jsonResp(Map<String, dynamic> body, [int status = 200]) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  group('AccountDeletionRepositoryImpl', () {
    test('status, sendDeleteCode (200 & 409 OWNS_SERVERS), and requestDeletion', () async {
      var return409OnSend = false;

      final client = MockClient((request) async {
        if (request.url.path == '/v1/users/delete/status.php') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['keySession'], 'initial_session');
          return _jsonResp({
            'success': true,
            'data': {
              'canDelete': false,
              'ownedServers': [
                {
                  'id': 1,
                  'name': 'My Server',
                  'pathAvatar': 'uploads/servers/1.png',
                },
              ],
              'verificationMethod': 'totp',
              'gracePeriodDays': 7,
            },
          });
        }

        if (request.url.path == '/v1/mail/send.php') {
          expect(request.bodyFields['type'], 'delete-account');
          expect(request.bodyFields['password'], 'secret123');
          expect(request.bodyFields['keySession'], 'initial_session');
          if (return409OnSend) {
            return _jsonResp({
              'success': false,
              'error': 'Вы владеете серверами',
              'errors': {
                'code': 'OWNS_SERVERS',
                'servers': [
                  {'id': 1, 'name': 'My Server'},
                ],
              },
            }, 409);
          }
          return _jsonResp({
            'success': true,
            'data': {'verificationMethod': 'email'},
          });
        }

        if (request.url.path == '/v1/users/delete/request.php') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['keySession'], 'initial_session');
          expect(body['password'], 'secret123');
          expect(body['inputCode'], '654321');
          return _jsonResp({
            'success': true,
            'message':
                'Запрос на удаление аккаунта принят. У вас есть 7 дней для его восстановления.',
            'data': {
              'deletionRequestedAt': '2026-12-26 12:00:00',
              'deletionScheduledAt': '2027-01-02 12:00:00',
              'gracePeriodDays': 7,
            },
          });
        }

        return _jsonResp({'success': false}, 404);
      });

      final httpClient = HttpClientService(
        client: client,
        secureStorage: _MemorySecureStorage(),
      );
      addTearDown(httpClient.dispose);
      final repo = AccountDeletionRepositoryImpl(httpClient);

      final status = (await repo.getStatus())
          .getOrElse(() => throw StateError('expected right'));
      expect(status.canDelete, isFalse);
      expect(status.isTotp, isTrue);
      expect(status.gracePeriodDays, 7);
      expect(status.ownedServers.single.name, 'My Server');
      expect(
        status.ownedServers.single.pathAvatar,
        'https://disalive.ru/uploads/servers/1.png',
      );

      final method = (await repo.sendDeleteCode(password: 'secret123'))
          .getOrElse(() => throw StateError('expected right'));
      expect(method, 'email');

      return409OnSend = true;
      final conflict = await repo.sendDeleteCode(password: 'secret123');
      expect(conflict.isLeft(), isTrue);
      conflict.fold((failure) {
        expect(failure, isA<ConflictFailure>());
        expect((failure as ConflictFailure).errors?['code'], 'OWNS_SERVERS');
      }, (_) => fail('expected conflict'));

      final req = (await repo.requestDeletion(
        password: 'secret123',
        inputCode: '654321',
      )).getOrElse(() => throw StateError('expected right'));
      expect(req.gracePeriodDays, 7);
      expect(req.deletionScheduledAt?.isUtc, isTrue);
      expect(req.message, contains('7 дней'));
    });
  });

  group('Pending deletion login, 410, 403 forced logout, and cancelDeletion', () {
    test('login handles pendingDeletion without saving session, 410 ACCOUNT_DELETED, and cancelDeletion restores session', () async {
      final storage = _MemorySecureStorage().._keySession = null;
      var loginMode = 'pending';

      final client = MockClient((request) async {
        if (request.url.path == '/php/login.php') {
          if (loginMode == 'pending') {
            return _jsonResp({
              'success': true,
              'data': {
                'pendingDeletion': true,
                'deletionScheduledAt': '2027-01-02 12:00:00',
                'requireTotp': true,
              },
            });
          }
          return _jsonResp({
            'success': false,
            'error': 'Аккаунт окончательно удалён',
            'errors': {'code': 'ACCOUNT_DELETED'},
          }, 410);
        }

        if (request.url.path == '/v1/users/delete/cancel.php') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['email'], 'neo@disalive.ru');
          expect(body['password'], 'secret123');
          expect(body['code'], '112233');
          return _jsonResp({
            'success': true,
            'message': 'Аккаунт успешно восстановлен!',
            'data': {
              'keySession': 'restored_session_key',
              'restored': true,
              'accountBanned': false,
            },
          });
        }

        return _jsonResp({
          'success': false,
          'error': 'Аккаунт находится на удалении',
          'errors': {'code': 'ACCOUNT_PENDING_DELETION'},
        }, 403);
      });

      final httpClient = HttpClientService(
        client: client,
        secureStorage: storage,
      );
      addTearDown(httpClient.dispose);
      final authRepo = AuthRepositoryImpl(
        httpClient: httpClient,
        secureStorage: storage,
      );

      final pending = (await authRepo.login('neo@disalive.ru', 'secret123', null))
          .getOrElse(() => throw StateError('expected right'));
      expect(pending.pendingDeletion, isTrue);
      expect(pending.requireTotp, isTrue);
      expect(pending.deletionScheduledAt?.isUtc, isTrue);
      expect(await storage.getKeySession(), isNull);

      loginMode = 'deleted';
      final deleted = await authRepo.login('neo@disalive.ru', 'secret123', null);
      expect(deleted.isLeft(), isTrue);
      deleted.fold(
        (f) => expect(f, isA<AccountDeletedFailure>()),
        (_) => fail('expected AccountDeletedFailure'),
      );

      final restored = (await authRepo.cancelDeletion(
        email: 'neo@disalive.ru',
        password: 'secret123',
        code: '112233',
      )).getOrElse(() => throw StateError('expected right'));
      expect(restored.restored, isTrue);
      expect(restored.keySession, 'restored_session_key');
      expect(await storage.getKeySession(), 'restored_session_key');

      // Any authenticated 403 with ACCOUNT_PENDING_DELETION emits on accountInvalidatedStream
      final invalidatedEvents = <String>[];
      final sub = httpClient.accountInvalidatedStream.listen(
        invalidatedEvents.add,
      );
      addTearDown(sub.cancel);

      final forced = await httpClient.postJson<Map<String, dynamic>>(
        endpoint: 'users/delete/status.php',
        data: const {},
        fromJson: (j) => Map<String, dynamic>.from(j as Map),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(forced.isLeft(), isTrue);
      expect(invalidatedEvents, ['Аккаунт находится на удалении']);
    });
  });

  group('UserModel.isDeleted', () {
    test('parses isDeleted and defaults displayName to Удалённый аккаунт', () {
      final deleted = UserModel.fromMap({
        'id': 77,
        'username': 'deleted_77',
        'isDeleted': 1,
      });
      expect(deleted.isDeleted, isTrue);
      expect(deleted.getDisplayName, 'Удалённый аккаунт');
      expect(deleted.toMap()['isDeleted'], isTrue);

      final normal = UserModel.fromMap({'id': 1, 'username': 'neo'});
      expect(normal.isDeleted, isFalse);
    });
  });
}
