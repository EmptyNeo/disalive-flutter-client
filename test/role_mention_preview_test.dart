import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/domain/repositories/role_member_repository.dart';
import 'package:disalive/presentation/features/message/widgets/message_link_text.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shimmer/shimmer.dart';

class _Roles implements RoleMemberRepository {
  final completer = Completer<Either<Failure, List<RoleMember>>>();
  List<RoleMember>? roles;

  @override
  Future<Either<Failure, List<RoleMember>>> get(int id, EntityType type) async {
    final result = await completer.future;
    result.fold((_) {}, (value) => roles = value);
    return result;
  }

  @override
  bool hasCached(EntityKey key) => roles != null;

  @override
  RoleMember? getByIdCached(int id) {
    for (final role in roles ?? const <RoleMember>[]) {
      if (role.id == id) return role;
    }
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('chat preview shimmers before showing role name', (tester) async {
    final repository = _Roles();
    sl.registerSingleton<RoleMemberRepository>(repository);
    addTearDown(() => sl.unregister<RoleMemberRepository>());
    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: MessageLinkText(
            text: 'Привет <@&42>',
            style: TextStyle(),
            preview: true,
            roleEntityKey: EntityKey(entityId: 7, entityType: EntityType.chat),
          ),
        ),
      ),
    );

    expect(find.byType(Shimmer), findsOneWidget);
    expect(find.textContaining('<@&42>'), findsNothing);

    repository.completer.complete(
      const Right([
        RoleMember(id: 42, entityId: 7, entityType: 'chat', name: 'Модераторы'),
      ]),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(Shimmer), findsNothing);
    expect(find.textContaining('@Модераторы'), findsOneWidget);
    expect(find.textContaining('<@&42>'), findsNothing);
  });
}
