import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/domain/models/ws/ws_event.dart';
import 'package:disalive/domain/repositories/role_member_repository.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/domain/utils/reserved_names.dart';
import 'package:disalive/presentation/features/chat/role_mention.dart';
import 'package:disalive/presentation/features/chat/user_mention.dart';
import 'package:disalive/presentation/features/role_members/bloc/role_members_bloc.dart';
import 'package:disalive/presentation/features/server/widgets/server_main_role_sheet.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRolesRepository implements RoleMemberRepository {
  final Map<EntityKey, List<RoleMember>> cache = {};
  List<int>? lastReorderedRoleIds;

  @override
  Future<Either<Failure, List<RoleMember>>> get(int id, EntityType type) async {
    final key = EntityKey(entityId: id, entityType: type);
    return Right(List.of(cache[key] ?? const []));
  }

  @override
  List<RoleMember> getCached(EntityKey key) => List.of(cache[key] ?? const []);

  @override
  void updateCache(EntityKey key, List<RoleMember> roles) {
    cache[key] = List.of(roles);
  }

  @override
  Future<Either<Failure, List<RoleMember>>> reorder(
    int entityId,
    EntityType entityType,
    List<int> roleIds,
  ) async {
    lastReorderedRoleIds = List.of(roleIds);
    final key = EntityKey(entityId: entityId, entityType: entityType);
    final existing = cache[key] ?? const <RoleMember>[];
    final byId = {for (final role in existing) role.id: role};
    final reorderedCustom = [
      for (var index = 0; index < roleIds.length; index++)
        byId[roleIds[index]]!.copyWith(sortOrder: index),
    ];
    updateCache(key, reorderedCustom);
    return Right(reorderedCustom);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('RoleMember isEveryone model', () {
    test('parses isEveryone from camelCase and snake_case, defaults to false', () {
      final everyoneCamel = RoleMember.fromMap({
        'id': 99,
        'name': 'everyone',
        'isEveryone': true,
        'sortOrder': 999999,
      });
      final everyoneSnake = RoleMember.fromMap({
        'id': 100,
        'name': 'everyone',
        'is_everyone': 1,
      });
      final normal = RoleMember.fromMap({'id': 1, 'name': 'Модератор'});

      expect(everyoneCamel.isEveryone, isTrue);
      expect(everyoneCamel.mentionLabel, 'everyone');
      expect(everyoneCamel.toMap()['isEveryone'], isTrue);
      expect(everyoneSnake.isEveryone, isTrue);
      expect(normal.isEveryone, isFalse);
      expect(normal.copyWith(isEveryone: true).isEveryone, isTrue);
    });
  });

  group('isReservedEveryoneName', () {
    test('detects everyone case-insensitively with leading @ and whitespace', () {
      expect(isReservedEveryoneName('everyone'), isTrue);
      expect(isReservedEveryoneName('EVERYONE'), isTrue);
      expect(isReservedEveryoneName('@everyone'), isTrue);
      expect(isReservedEveryoneName('  @@EveryOne  '), isTrue);
      expect(isReservedEveryoneName('everyone1'), isFalse);
      expect(isReservedEveryoneName('my_everyone'), isFalse);
      expect(isReservedEveryoneName(''), isFalse);
    });
  });

  group('Member filters out @everyone role', () {
    test('fromMap drops isEveryone from role and roles while keeping normal roles', () {
      final member = Member.fromMap({
        'id': 1,
        'fkUser': 42,
        'fkRole': 99,
        'role': {'id': 99, 'name': 'everyone', 'isEveryone': true},
        'roles': [
          {'id': 99, 'name': 'everyone', 'isEveryone': true},
          {'id': 5, 'name': 'Админ', 'isEveryone': false},
        ],
      });

      expect(member.role, isNull);
      expect(member.fkRole, isNull);
      expect(member.roles.map((r) => r.id), [5]);
    });

    test('fromMap preserves legacy fkRole when role map is omitted', () {
      final member = Member.fromMap({'id': 1, 'fkUser': 42, 'fkRole': 7});
      expect(member.fkRole, 7);
    });

    test('withAssignedRole ignores isEveryone', () {
      const member = Member(id: 1, fkUser: 42);
      final updated = member.withAssignedRole(
        const RoleMember(id: 99, name: 'everyone', isEveryone: true),
      );
      expect(updated.roles, isEmpty);
      expect(updated.role, isNull);
    });
  });

  group('RoleMembersBloc with @everyone', () {
    test('separates everyoneRole from customRoles and omits @everyone from reorder API', () async {
      final repo = _FakeRolesRepository();
      final key = EntityKey(entityId: 10, entityType: EntityType.server);
      repo.updateCache(key, const [
        RoleMember(id: 1, name: 'Админ', sortOrder: 0),
        RoleMember(id: 2, name: 'Модератор', sortOrder: 1),
        RoleMember(
          id: 99,
          name: 'everyone',
          sortOrder: 999999,
          isEveryone: true,
        ),
      ]);
      final bus = WsEventBus();
      final bloc = RoleMembersBloc(
        repo,
        bus,
        entityId: 10,
        entityType: EntityType.server,
      );

      final done = bloc.stream.firstWhere(
        (state) =>
            state is RoleMembersLoaded &&
            !state.isSavingOrder &&
            state.customRoles.first.id == 2,
      );
      bloc.add(const ReorderRoleMembers([2, 1]));
      final state = await done as RoleMembersLoaded;

      expect(repo.lastReorderedRoleIds, [2, 1]);
      expect(state.customRoles.map((r) => r.id), [2, 1]);
      expect(state.everyoneRole?.id, 99);
      expect(state.roles.last.isEveryone, isTrue);

      bus.dispatch(
        WsEvent(
          table: 'RoleMembers',
          action: ActionType.update,
          data: {
            'entityId': 10,
            'entityType': 'server',
            'role': {
              'id': 99,
              'name': 'everyone',
              'isEveryone': true,
              'permissions': {'sendMessages': false},
            },
          },
          isSelf: false,
        ),
      );
      final updated =
          await bloc.stream.firstWhere(
                (s) =>
                    s is RoleMembersLoaded &&
                    s.everyoneRole?.permissions?['sendMessages'] == false,
              )
              as RoleMembersLoaded;

      expect(updated.customRoles.map((r) => r.id), [2, 1]);
      expect(updated.everyoneRole?.id, 99);

      await bloc.close();
      bus.dispose();
    });
  });

  group('Mentions with @everyone', () {
    test('UserMention.findAll skips @everyone in any case', () {
      final mentions = UserMention.findAll('Привет @everyone, @EVERYONE и @neo!');
      expect(mentions.map((m) => m.username), ['neo']);
    });

    test('RoleMention.findEveryoneTextAll matches standalone @everyone case-insensitively', () {
      const sample =
          'Привет @everyone и @EVERYONE! Не путать с test@everyone.ru или @everyone1.';
      final matches = RoleMention.findEveryoneTextAll(sample).toList();
      expect(matches.length, 2);
      expect(sample.substring(matches[0].start, matches[0].end), '@everyone');
      expect(sample.substring(matches[1].start, matches[1].end), '@EVERYONE');
    });
  });

  group('ServerMainRoleSheet excludes @everyone', () {
    testWidgets('does not render isEveryone role in main role picker', (tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: CupertinoPageScaffold(
            child: ServerMainRoleSheet(
              roles: [
                RoleMember(id: 99, name: 'everyone', isEveryone: true),
                RoleMember(id: 7, name: 'Участник'),
              ],
              selectedRoleId: null,
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('main_role_99')), findsNothing);
      expect(find.byKey(const ValueKey('main_role_7')), findsOneWidget);
    });
  });
}
