import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/invite_data.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/repositories/invite_repository.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/domain/services/invite_deep_link.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/features/invites/bloc/invites_bloc.dart';
import 'package:disalive/presentation/features/invites/widgets/invite_deep_link_sheet.dart';
import 'package:disalive/presentation/features/message/widgets/invite_message_card.dart';
import 'package:disalive/presentation/features/server/bloc/servers_bloc.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeInviteRepository implements InviteRepository {
  Either<Failure, InviteDetails> lookupResult = const Right(
    InviteDetails(
      invite: InviteData(id: 1, entityId: 5, entityType: 'server', code: 'Ab12'),
      server: Server(id: 5, name: 'Disalive Club', memberCount: 42),
    ),
  );
  String? lookedUpCode;

  @override
  Future<Either<Failure, InviteDetails>> getByCode(String code) async {
    lookedUpCode = code;
    return lookupResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeServerRepository implements ServerRepository {
  @override
  List<Server> getCached() => const [];

  @override
  int? get selectedServerId => null;

  @override
  void clear() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('InviteDeepLink', () {
    test('parses valid disalive://invite/<code> links including vanity codes', () {
      final regular = InviteDeepLink.forCode('Ab12Cd34');
      expect(regular.toString(), 'disalive://invite/Ab12Cd34');
      expect(InviteDeepLink.codeFrom(regular), 'Ab12Cd34');

      expect(
        InviteDeepLink.codeFrom(Uri.parse('disalive://invite/my-server_1')),
        'my-server_1',
      );
    });

    test('rejects unrelated or incomplete links', () {
      expect(
        InviteDeepLink.codeFrom(Uri.parse('https://disalive.ru/invite/Ab12')),
        isNull,
      );
      expect(InviteDeepLink.codeFrom(Uri.parse('disalive://invite/')), isNull);
      expect(
        InviteDeepLink.codeFrom(Uri.parse('disalive://invite/Ab12/extra')),
        isNull,
      );
      expect(
        InviteDeepLink.codeFrom(Uri.parse('disalive://profiles/alex')),
        isNull,
      );
    });
  });

  group('InviteDeepLinkSheet', () {
    testWidgets('loads invite by code and renders InviteMessageCard', (
      tester,
    ) async {
      final repo = _FakeInviteRepository();
      final serversBloc = ServersBloc(_FakeServerRepository(), WsEventBus());
      final invitesBloc = InvitesBloc(repo);
      addTearDown(serversBloc.close);
      addTearDown(invitesBloc.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: serversBloc),
            BlocProvider.value(value: invitesBloc),
          ],
          child: CupertinoApp(
            home: CupertinoPageScaffold(
              child: InviteDeepLinkSheet(
                code: 'my-server',
                inviteRepository: repo,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.lookedUpCode, 'my-server');
      expect(find.byType(InviteMessageCard), findsOneWidget);
      expect(find.text('Disalive Club'), findsOneWidget);
    });

    testWidgets('shows error message when invite lookup fails', (tester) async {
      final repo = _FakeInviteRepository()
        ..lookupResult = Left(ClientFailure('Приглашение не найдено'));
      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: InviteDeepLinkSheet(code: 'bad', inviteRepository: repo),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Приглашение не найдено'), findsOneWidget);
      expect(find.text('Закрыть'), findsOneWidget);
    });
  });
}
