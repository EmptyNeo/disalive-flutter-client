import 'dart:async';
import 'package:dartz/dartz.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/entity_access.dart';
import 'package:disalive/domain/models/entity_ban.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/models/ws/ws_event.dart';
import 'package:disalive/domain/repositories/chat_repository.dart';
import 'package:disalive/domain/repositories/members_repository.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/domain/services/entity_access_service.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/features/members/bloc/members_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _Members implements MembersRepository {
  int accessCalls = 0;
  @override
  Future<Either<Failure, EntityAccess>> checkAccess(EntityKey key) async {
    accessCalls++;
    return const Right(EntityAccess());
  }

  @override
  Future<List<Member>> getCached(EntityKey key) async => [];
  @override
  void clear([EntityKey? key]) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Servers implements ServerRepository {
  List<Server> servers = [];
  @override
  List<Server> getCached() => servers;
  @override
  Server? getByIdCached(int id) => servers.where((s) => s.id == id).firstOrNull;
  @override
  void updateCache(List<Server> value) => servers = value;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Chats implements ChatRepository {
  List<Chat> chats = [];
  Chat? current;
  @override
  List<Chat> getCached() => chats;
  @override
  Chat? getCurrentChat() => current;
  @override
  void setCurrentChat(Chat chat) => current = chat;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Users implements UserRepository {
  @override
  UserModel? getCurrentUser() => const UserModel(id: 9);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async => sl.reset());
  tearDown(() async => sl.reset());
  test('ban survives model copies and null clears it explicitly', () {
    const raw = {'reason': 'Причина', 'expiresAt': null};
    final server = Server.fromMap({'id': 2, 'ban': raw});
    final chat = Chat.fromMap({'chatId': 3, 'name': 'Группа', 'ban': raw});
    expect(server.copyWith(name: 'Новое').ban?.reason, 'Причина');
    expect(chat.copyWith(name: 'Новое').ban?.reason, 'Причина');
    expect(server.copyWith(clearBan: true).toMap()['ban'], isNull);
    expect(chat.copyWith(clearBan: true).hasBanInfo, true);
    expect(Server.fromMap({'id': 2, 'ban': null}).hasBanInfo, true);
    expect(Server.fromMap({'id': 2}).hasBanInfo, false);
    expect(Chat.fromMap(chat.toMap()).ban, chat.ban);
  });

  test(
    'known list ban data bypasses access request, including expired bans',
    () async {
      final members = _Members();
      final servers = _Servers()
        ..servers = [
          Server.fromMap({'id': 2, 'ban': null}),
          const Server(id: 4, ban: EntityBan(reason: 'Бан')),
          const Server(
            id: 5,
            ban: EntityBan(expiresAt: '2000-01-01T00:00:00Z'),
          ),
        ];
      sl.registerSingleton<MembersRepository>(members);
      sl.registerSingleton<ServerRepository>(servers);
      for (final id in [2, 4, 5]) {
        final access = await resolveEntityAccess(
          EntityKey(entityId: id, entityType: EntityType.server),
        );
        expect(
          access.getOrElse(() => throw StateError('Failure')).banned,
          id == 4,
        );
      }
      expect(members.accessCalls, 0);
      servers.servers.add(const Server(id: 6));
      const key = EntityKey(entityId: 6, entityType: EntityType.server);
      await resolveEntityAccess(key);
      await resolveEntityAccess(key);
      expect(members.accessCalls, 1);
    },
  );

  for (final type in EntityType.values) {
    test(
      'own $type ban and unban update models without a members page',
      () async {
        final members = _Members();
        final servers = _Servers()
          ..servers = [
            Server.fromMap({'id': 2, 'ban': null}),
          ];
        final chats = _Chats()
          ..chats = [
            Chat.fromMap({'chatId': 2, 'name': 'Группа', 'ban': null}),
          ];
        chats.current = chats.chats.single;
        sl.registerSingleton<MembersRepository>(members);
        sl.registerSingleton<ServerRepository>(servers);
        sl.registerSingleton<ChatRepository>(chats);
        sl.registerSingleton<UserRepository>(_Users());
        final bus = WsEventBus();
        var notified = Completer<void>();
        final bloc = MembersBloc(
          members,
          bus,
          onOwnBanChanged: (_, _) => notified.complete(),
        )..setupListeners();
        addTearDown(() async {
          await bloc.close();
          bus.dispose();
        });
        bus.dispatch(
          WsEvent(
            table: 'EntityModeration',
            action: ActionType.update,
            isSelf: true,
            data: {
              'entityId': 2,
              'entityType': type.value,
              'action': 'ban',
              'active': true,
              'reason': 'Причина',
            },
          ),
        );
        await notified.future;
        EntityBan? ban() => type == EntityType.server
            ? servers.servers.single.ban
            : chats.chats.single.ban;
        expect(ban()?.reason, 'Причина');
        notified = Completer<void>();
        bus.dispatch(
          WsEvent(
            table: 'EntityModeration',
            action: ActionType.update,
            isSelf: true,
            data: {
              'entityId': 2,
              'entityType': type.value,
              'action': 'ban',
              'active': false,
            },
          ),
        );
        await notified.future;
        expect(ban(), isNull);
        final result = await resolveEntityAccess(
          EntityKey(entityId: 2, entityType: type),
        );
        expect(
          result.getOrElse(() => throw StateError('Failure')).banned,
          false,
        );
        expect(members.accessCalls, 0);
        if (type == EntityType.chat) expect(chats.current!.ban, isNull);
      },
    );
  }
}
