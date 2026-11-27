import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/role_member.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const moderator = RoleMember(
    id: 2,
    name: 'Модератор',
    sortOrder: 0,
    permissions: {'manageRoles': true},
  );
  const vip = RoleMember(
    id: 3,
    name: 'VIP',
    sortOrder: 1,
    permissions: {'sendMessages': true},
  );

  test('reads all assigned roles and keeps the server primary role', () {
    final member = Member.fromMap({
      'fkUser': 7,
      'fkRole': 2,
      'role': moderator.toMap(),
      'roles': [moderator.toMap(), vip.toMap()],
    });

    expect(member.roles.map((role) => role.id), [2, 3]);
    expect(member.role?.id, 2);
    expect(member.hasRole(3), isTrue);
    expect(Member.fromMap(member.toMap()).roles, member.roles);
  });

  test('adding and removing one role preserves the other roles', () {
    final member = Member(
      fkUser: 7,
      fkRole: 2,
      role: moderator,
      roles: [moderator],
    );
    final added = member.withAssignedRole(vip);
    expect(added.roles.map((role) => role.id), [2, 3]);
    expect(added.fkRole, 2);
    expect(added.role?.permissions, {
      'manageRoles': true,
      'sendMessages': true,
    });

    final removed = added.withoutRole(2);
    expect(removed.roles.map((role) => role.id), [3]);
    expect(removed.fkRole, 3);
    expect(removed.role?.id, 3);
    expect(removed.hasRole(2), isFalse);
  });
}
