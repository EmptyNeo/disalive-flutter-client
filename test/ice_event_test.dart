import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/domain/models/ice_event.dart';
import 'package:disalive/domain/models/ws/ws_event.dart';
import 'package:disalive/domain/repositories/ice_event_repository.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/features/ice_event/bloc/ice_event_bloc.dart';
import 'package:disalive/presentation/features/ice_event/widgets/ice_glass_surface.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeIceEventRepository implements IceEventRepository {
  Either<Failure, IceEventStateResponse> stateResult = Right(
    IceEventStateResponse.fromMap(_sampleStateJson()),
  );
  Either<Failure, IceEventClickResult>? clickResult;
  Either<Failure, IceEventLeaderboardPage>? leaderboardResult;
  Either<Failure, AvatarDecoration?> equipResult = const Right(
    AvatarDecoration(
      id: 77,
      name: 'Новогодняя шапка',
      pathImage: '/resources/avatar-decorations/santa-hat.svg',
    ),
  );
  Either<Failure, IceEventSnowballResult>? snowballResult;
  Either<Failure, IceEventSelfShieldResult>? selfShieldResult;

  int getStateCalls = 0;
  int clickCalls = 0;
  int leaderboardCalls = 0;
  int lastLeaderboardPage = 0;
  int snowballCalls = 0;
  int selfShieldCalls = 0;

  @override
  Future<Either<Failure, IceEventStateResponse>> getState() async {
    getStateCalls++;
    return stateResult;
  }

  @override
  Future<Either<Failure, IceEventClickResult>> click(int eventId) async {
    clickCalls++;
    return clickResult ??
        Right(
          IceEventClickResult(
            ok: true,
            eventId: eventId,
            totalClicks: 142001,
            targetClicks: 1000000,
            userClicks: 51,
            cooldownMs: 500,
            completed: false,
            user: const IceEventUser(
              userId: 10,
              username: 'neo',
              displayName: 'Neo',
              clicks: 51,
            ),
          ),
        );
  }

  @override
  Future<Either<Failure, IceEventLeaderboardPage>> getLeaderboard({
    required int eventId,
    int page = 1,
    int limit = 25,
  }) async {
    leaderboardCalls++;
    lastLeaderboardPage = page;
    return leaderboardResult ??
        Right(
          IceEventLeaderboardPage(
            items: [
              IceEventLeaderboardItem(
                rank: page == 1 ? 1 : 26,
                userId: page == 1 ? 10 : 99,
                username: page == 1 ? 'neo' : 'frost',
                displayName: page == 1 ? 'Neo' : 'Frost',
                clicks: page == 1 ? 500 : 120,
                isCurrentUser: page == 1,
              ),
            ],
            page: page,
            limit: limit,
            totalParticipants: 30,
            hasMore: page == 1,
          ),
        );
  }

  @override
  Future<Either<Failure, AvatarDecoration?>> equipReward(int eventId) async {
    return equipResult;
  }

  @override
  Future<Either<Failure, IceEventSnowballResult>> throwSnowball({
    required int eventId,
    required int targetUserId,
  }) async {
    snowballCalls++;
    return snowballResult ??
        Right(
          IceEventSnowballResult(
            ok: true,
            eventId: eventId,
            targetUserId: targetUserId,
            target: IceEventUser(
              userId: targetUserId,
              username: 'alex',
              displayName: 'Alex',
            ),
            attackerSnowballs: 1,
            frozenUntil: DateTime.now().toUtc().add(
              const Duration(seconds: 15),
            ),
            shieldUntil: DateTime.now().toUtc().add(
              const Duration(seconds: 60),
            ),
            freezeSeconds: 15,
          ),
        );
  }

  @override
  Future<Either<Failure, IceEventSelfShieldResult>> activateSelfShield(
    int eventId,
  ) async {
    selfShieldCalls++;
    return selfShieldResult ??
        Right(
          IceEventSelfShieldResult(
            ok: true,
            eventId: eventId,
            snowballs: 0,
            shieldUntil: DateTime.now().toUtc().add(
              const Duration(seconds: 25),
            ),
            shieldSeconds: 25,
            addedSeconds: 25,
            cost: 3,
          ),
        );
  }
}

Map<String, dynamic> _sampleStateJson({
  String status = 'active',
  int totalClicks = 142000,
  int targetClicks = 1000000,
}) => {
  'available': true,
  'isAdmin': false,
  'serverTime': '2026-12-11T10:00:00Z',
  'event': {
    'id': 5,
    'title': 'Ледяной куб',
    'status': status,
    'targetClicks': targetClicks,
    'totalClicks': totalClicks,
    'progressPercent': (totalClicks / targetClicks) * 100.0,
    'cooldownMs': 500,
    'durationDays': 14,
    'startedAt': '2026-12-10T00:00:00Z',
    'endsAt': '2026-12-24T00:00:00Z',
    'isVisible': true,
    'totalParticipants': 42,
    'activeNow': 3,
    'rewards': {
      'participantDecoration': {
        'id': 1,
        'name': 'Новогодняя шапка',
        'pathImage': '/resources/avatar-decorations/santa-hat.svg',
      },
      'uniqueDecoration': {
        'id': 2,
        'name': 'Легендарная шапка',
        'pathImage': '/resources/avatar-decorations/santa-hat-unique.svg',
      },
      'silverDecoration': {
        'id': 21,
        'name': 'Серебряная шапка',
        'pathImage': '/resources/avatar-decorations/santa-hat-silver.svg',
      },
      'bronzeDecoration': {
        'id': 22,
        'name': 'Бронзовая шапка',
        'pathImage': '/resources/avatar-decorations/santa-hat-bronze.svg',
      },
      'participantBadge': {
        'id': 3,
        'name': 'Покоритель льда',
        'iconPath': '/resources/badges/ice_event_participant.svg',
      },
      'uniqueBadge': {
        'id': 4,
        'name': 'Легенда ледяного куба',
        'iconPath': '/resources/badges/ice_event_champion.svg',
      },
      'silverBadge': {
        'id': 5,
        'name': 'Серебряный призёр',
        'iconPath': '/resources/badges/ice_event_silver.svg',
      },
      'bronzeBadge': {
        'id': 6,
        'name': 'Бронзовый призёр',
        'iconPath': '/resources/badges/ice_event_bronze.svg',
      },
    },
    'secondUserId': 10,
    'thirdUserId': 30,
    'podium': {
      'first': {
        'userId': 1,
        'username': 'champ',
        'displayName': 'Champion',
        'clicks': 5000,
      },
      'second': {
        'userId': 10,
        'username': 'neo',
        'displayName': 'Neo',
        'clicks': 3000,
      },
      'third': {
        'userId': 30,
        'username': 'bronze',
        'displayName': 'Bronze',
        'clicks': 2000,
      },
    },
    'me': {
      'userId': 10,
      'clicks': 50,
      'rank': 2,
      'username': 'neo',
      'displayName': 'Neo',
      'snowballs': 2,
      'snowballProgress': 14,
      'clicksPerSnowball': 25,
      'maxSnowballs': 3,
      'nextTarget': {
        'targetRank': 1,
        'clicksNeeded': 15,
        'targetName': 'Leader',
      },
    },
  },
};

void main() {
  group('IceEvent models & formatting', () {
    test('parses IceEventStateResponse and computes progress/remaining', () {
      final resp = IceEventStateResponse.fromMap(_sampleStateJson());
      expect(resp.available, isTrue);
      expect(resp.event, isNotNull);
      expect(resp.event!.id, 5);
      expect(resp.event!.status, IceEventStatus.active);
      expect(resp.event!.remainingClicks, 858000);
      expect(resp.event!.computedPercent, closeTo(14.2, 0.01));
      expect(
        resp.event!.rewards.participantDecoration?.imageUrl,
        'https://disalive.ru/resources/avatar-decorations/santa-hat.svg',
      );
      expect(
        resp.event!.rewards.silverDecoration?.imageUrl,
        'https://disalive.ru/resources/avatar-decorations/santa-hat-silver.svg',
      );
      expect(
        resp.event!.rewards.bronzeDecoration?.imageUrl,
        'https://disalive.ru/resources/avatar-decorations/santa-hat-bronze.svg',
      );
      expect(
        resp.event!.rewards.silverBadge?.imageUrl,
        'https://disalive.ru/resources/badges/ice_event_silver.svg',
      );
      expect(
        resp.event!.rewards.bronzeBadge?.imageUrl,
        'https://disalive.ru/resources/badges/ice_event_bronze.svg',
      );
      expect(resp.event!.podium?.first?.userId, 1);
      expect(resp.event!.podium?.second?.userId, 10);
      expect(resp.event!.podium?.third?.userId, 30);
      expect(resp.event!.currentUserPodiumPlace, 2);
      expect(resp.event!.me?.nextTarget?.targetRank, 1);
      expect(resp.event!.me?.nextTarget?.clicksNeeded, 15);
    });

    test('formats numbers and destruction stages', () {
      expect(IceEventFormatting.formatNumber(1000000), '1 000 000');
      expect(IceEventFormatting.stageTitle(10, false), 'Вечная мерзлота');
      expect(IceEventFormatting.stageTitle(25, false), 'Первые трещины');
      expect(IceEventFormatting.stageTitle(52, false), 'Лёд трещит!');
      expect(IceEventFormatting.stageTitle(80, false), 'Почти пробили!');
      expect(IceEventFormatting.stageTitle(96, false), 'Финальный удар!');
      expect(IceEventFormatting.stageTitle(100, true), 'Лёд разбит!');
    });
  });

  group('IceEventBloc', () {
    late _FakeIceEventRepository repo;
    late WsEventBus bus;
    late IceEventBloc bloc;

    setUp(() {
      repo = _FakeIceEventRepository();
      bus = WsEventBus();
      bloc = IceEventBloc(repo, bus);
    });

    tearDown(() async {
      await bloc.close();
      bus.dispose();
    });

    test('loads state and handles click with flying animation', () async {
      final flying = <IceEventFlyingClick>[];
      final sub = bloc.flyingClicksStream.listen(flying.add);
      addTearDown(sub.cancel);

      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.isVisibleWidget, isTrue);
      expect(bloc.state.event!.totalClicks, 142000);

      bloc.add(const IceEventClicked(isCritical: true));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.clickCalls, 1);
      expect(bloc.state.event!.totalClicks, 142001);
      expect(bloc.state.event!.me!.clicks, 51);
      expect(flying, hasLength(1));
      expect(flying.first.isSelf, isTrue);
      expect(flying.first.isCritical, isTrue);
    });

    test('429 RateLimitFailure silently extends cooldown without error toast', () async {
      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      repo.clickResult = const Left(
        RateLimitFailure('Too fast', retryAfterMs: 350),
      );
      bloc.add(const IceEventClicked());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.errorMessage, isNull);
      expect(bloc.state.errorNonce, 0);
      expect(bloc.state.cooldownDurationMs, 350);
      expect(bloc.state.cooldownUntil, isNotNull);
    });

    test('409 ConflictFailure triggers silent state reload', () async {
      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.getStateCalls, 1);

      repo.clickResult = const Left(ConflictFailure('Already completed'));
      bloc.add(const IceEventClicked());
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(repo.getStateCalls, 2);
      expect(bloc.state.errorMessage, isNull);
    });

    test('handles WS CLICK, COMPLETE and HIDE events', () async {
      final flying = <IceEventFlyingClick>[];
      final sub = bloc.flyingClicksStream.listen(flying.add);
      addTearDown(sub.cancel);

      bloc.add(const LoadIceEventState());
      bloc.add(const SetIceEventScreenOpen(true));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Remote click (isSelf == false) updates totalClicks & emits flying click
      bus.dispatch(
        WsEvent(
          table: 'IceCubeEvent',
          action: ActionType.update,
          isSelf: false,
          data: {
            'nameAction': 'CLICK',
            'eventId': 5,
            'totalClicks': 142010,
            'targetClicks': 1000000,
            'user': {
              'id': 99,
              'username': 'frost',
              'displayName': 'Frost',
            },
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.event!.totalClicks, 142010);
      expect(flying, hasLength(1));
      expect(flying.first.isSelf, isFalse);

      // COMPLETE triggers completion cutscene and updates podium
      bus.dispatch(
        WsEvent(
          table: 'IceCubeEvent',
          action: ActionType.update,
          isSelf: false,
          data: {
            'nameAction': 'COMPLETE',
            'eventId': 5,
            'totalClicks': 1000000,
            'targetClicks': 1000000,
            'completed': true,
            'podium': {
              'first': {
                'userId': 1,
                'username': 'champ',
                'displayName': 'Champion',
                'clicks': 5000,
              },
              'second': {
                'userId': 10,
                'username': 'neo',
                'displayName': 'Neo',
                'clicks': 3000,
              },
              'third': {
                'userId': 30,
                'username': 'bronze',
                'displayName': 'Bronze',
                'clicks': 2000,
              },
            },
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.shouldPlayCompletionCutscene, isTrue);
      expect(bloc.state.event?.podium?.third?.userId, 30);
      expect(bloc.state.event?.currentUserPodiumPlace, 2);

      // HIDE clears event and hides widget immediately
      bus.dispatch(
        WsEvent(
          table: 'IceCubeEvent',
          action: ActionType.update,
          isSelf: false,
          data: {'nameAction': 'HIDE'},
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.hiddenByAdmin, isTrue);
      expect(bloc.state.isVisibleWidget, isFalse);
      expect(bloc.state.event, isNull);
    });

    test('paginates leaderboard and equips reward', () async {
      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bloc.add(const LoadIceEventLeaderboard());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.leaderboardItems, hasLength(1));
      expect(bloc.state.leaderboardHasMore, isTrue);

      bloc.add(const LoadIceEventLeaderboard(loadMore: true));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.leaderboardItems, hasLength(2));
      expect(bloc.state.leaderboardPage, 2);
      expect(bloc.state.leaderboardHasMore, isFalse);

      bloc.add(const EquipIceEventReward());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.equipSuccessNonce, 1);
      expect(bloc.state.equippedDecoration?.id, 77);
    });

    test('handles earnedSnowball, 423 FrozenFailure, throwSnowball and WS FROZEN', () async {
      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.event?.me?.snowballs, 2);
      expect(bloc.state.event?.me?.snowballProgress, 14);

      // Click with earnedSnowball == true
      repo.clickResult = const Right(
        IceEventClickResult(
          ok: true,
          eventId: 5,
          totalClicks: 142001,
          targetClicks: 1000000,
          userClicks: 51,
          cooldownMs: 10,
          completed: false,
          snowballs: 3,
          snowballProgress: 0,
          clicksPerSnowball: 25,
          maxSnowballs: 3,
          earnedSnowball: true,
        ),
      );
      bloc.add(const IceEventClicked());
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(bloc.state.event?.me?.snowballs, 3);
      expect(bloc.state.earnedSnowballNonce, 1);

      // Load leaderboard and throw snowball at user 99
      bloc.add(const LoadIceEventLeaderboard());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const LoadIceEventLeaderboard(loadMore: true));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bloc.add(const ThrowIceEventSnowball(99));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.snowballCalls, 1);
      expect(bloc.state.event?.me?.snowballs, 1);
      expect(bloc.state.infoToastNonce, 1);
      final targetItem = bloc.state.leaderboardItems.firstWhere(
        (i) => i.userId == 99,
      );
      expect(targetItem.frozenUntil, isNotNull);
      expect(targetItem.shieldUntil, isNotNull);

      // WS FROZEN sets frozenUntil/frozenBy and increments incomingFreezeNonce
      final freezeUntil = DateTime.now().toUtc().add(
        const Duration(seconds: 15),
      );
      bus.dispatch(
        WsEvent(
          table: 'IceCubeEvent',
          action: ActionType.update,
          isSelf: false,
          data: {
            'nameAction': 'FROZEN',
            'eventId': 5,
            'attacker': {'id': 42, 'username': 'alex', 'displayName': 'Alex'},
            'frozenUntil': freezeUntil.toIso8601String(),
            'freezeSeconds': 15,
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.incomingFreezeNonce, 1);
      expect(bloc.state.event?.me?.frozenBy, 'Alex');
      expect(bloc.state.event?.me?.frozenUntil, isNotNull);
    });

    test('423 FrozenFailure enables freeze overlay silently without error toast', () async {
      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final freezeUntil = DateTime.now().toUtc().add(
        const Duration(seconds: 12),
      );
      repo.clickResult = Left(
        FrozenFailure(
          'Frozen',
          frozenUntil: freezeUntil,
          frozenBy: 'Alex',
          remainingMs: 12000,
        ),
      );
      bloc.add(const IceEventClicked());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.errorMessage, isNull);
      expect(bloc.state.errorNonce, 0);
      expect(bloc.state.event?.me?.frozenBy, 'Alex');
      expect(bloc.state.event?.me?.frozenUntil, isNotNull);
    });

    test('handles snowball extend (+1s) via HTTP and WS FROZEN', () async {
      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final extendedUntil = DateTime.now().toUtc().add(
        const Duration(seconds: 16),
      );
      repo.snowballResult = Right(
        IceEventSnowballResult(
          ok: true,
          eventId: 5,
          targetUserId: 99,
          target: const IceEventUser(
            userId: 99,
            username: 'frost',
            displayName: 'Frost',
          ),
          attackerSnowballs: 1,
          frozenUntil: extendedUntil,
          freezeSeconds: 16,
          extended: true,
          addedSeconds: 1,
        ),
      );

      bloc.add(const ThrowIceEventSnowball(99));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.infoToastMessage, '+1с к заморозке Frost!');

      // WS FROZEN with extended: true
      bus.dispatch(
        WsEvent(
          table: 'IceCubeEvent',
          action: ActionType.update,
          isSelf: false,
          data: {
            'nameAction': 'FROZEN',
            'eventId': 5,
            'attacker': {'id': 42, 'username': 'alex', 'displayName': 'Alex'},
            'frozenUntil': extendedUntil.toIso8601String(),
            'freezeSeconds': 16,
            'extended': true,
            'addedSeconds': 1,
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.incomingFreezeNonce, 1);
      expect(bloc.state.incomingFreezeExtended, isTrue);
      expect(bloc.state.incomingFreezeAddedSeconds, 1);
      expect(bloc.state.event?.me?.frozenBy, 'Alex');
    });

    test('handles shield_hit (-3s / broken) via HTTP and WS SHIELD_HIT', () async {
      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const LoadIceEventLeaderboard());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const LoadIceEventLeaderboard(loadMore: true));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final reducedUntil = DateTime.now().toUtc().add(
        const Duration(seconds: 20),
      );
      repo.snowballResult = Right(
        IceEventSnowballResult(
          ok: true,
          eventId: 5,
          targetUserId: 99,
          target: const IceEventUser(
            userId: 99,
            username: 'frost',
            displayName: 'Frost',
          ),
          attackerSnowballs: 1,
          shieldUntil: reducedUntil,
          mode: 'shield_hit',
          shieldReduced: true,
          shieldBroken: false,
          reducedSeconds: 3,
          shieldSeconds: 20,
        ),
      );
      bloc.add(const ThrowIceEventSnowball(99));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.infoToastMessage, '-3с от щита Frost!');
      expect(
        bloc.state.leaderboardItems
            .firstWhere((i) => i.userId == 99)
            .shieldUntil,
        reducedUntil,
      );

      // Shield broken completely
      repo.snowballResult = const Right(
        IceEventSnowballResult(
          ok: true,
          eventId: 5,
          targetUserId: 99,
          target: IceEventUser(
            userId: 99,
            username: 'frost',
            displayName: 'Frost',
          ),
          attackerSnowballs: 0,
          shieldUntil: null,
          mode: 'shield_hit',
          shieldReduced: true,
          shieldBroken: true,
          reducedSeconds: 3,
          shieldSeconds: 0,
        ),
      );
      bloc.add(const ThrowIceEventSnowball(99));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.infoToastMessage, 'Щит Frost полностью пробит!');
      expect(
        bloc.state.leaderboardItems
            .firstWhere((i) => i.userId == 99)
            .shieldUntil,
        isNull,
      );

      // WS SHIELD_HIT (reduced, then broken)
      bus.dispatch(
        WsEvent(
          table: 'IceCubeEvent',
          action: ActionType.update,
          isSelf: false,
          data: {
            'nameAction': 'SHIELD_HIT',
            'eventId': 5,
            'attacker': {'id': 42, 'username': 'alex', 'displayName': 'Alex'},
            'shieldUntil': reducedUntil.toIso8601String(),
            'shieldSeconds': 20,
            'reducedSeconds': 3,
            'shieldReduced': true,
            'shieldBroken': false,
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.event?.me?.shieldUntil, reducedUntil);
      expect(bloc.state.infoToastMessage, 'Alex сбил -3с с вашего щита!');

      bus.dispatch(
        WsEvent(
          table: 'IceCubeEvent',
          action: ActionType.update,
          isSelf: false,
          data: {
            'nameAction': 'SHIELD_HIT',
            'eventId': 5,
            'attacker': {'id': 42, 'username': 'alex', 'displayName': 'Alex'},
            'shieldUntil': null,
            'shieldSeconds': 0,
            'reducedSeconds': 3,
            'shieldReduced': true,
            'shieldBroken': true,
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.event?.me?.shieldUntil, isNull);
      expect(bloc.state.infoToastMessage, 'Alex полностью пробил ваш щит!');
    });

    test('activates self shield (+25s) and handles errors', () async {
      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final shieldUntil = DateTime.now().toUtc().add(
        const Duration(seconds: 40),
      );
      repo.selfShieldResult = Right(
        IceEventSelfShieldResult(
          ok: true,
          eventId: 5,
          snowballs: 0,
          shieldUntil: shieldUntil,
          shieldSeconds: 40,
          addedSeconds: 25,
          cost: 3,
        ),
      );

      bloc.add(const ActivateIceEventSelfShield());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.selfShieldCalls, 1);
      expect(bloc.state.event?.me?.snowballs, 0);
      expect(bloc.state.event?.me?.shieldUntil, shieldUntil);
      expect(bloc.state.statusNoticeNonce, 1);
      expect(
        bloc.state.statusNoticeMessage,
        'Защита продлена на +25с! (Щит: 40с)',
      );

      // 423 error surfaces via errorMessage/errorNonce (CustomToast)
      repo.selfShieldResult = const Left(
        FrozenFailure('Нельзя активировать щит, пока вы заморожены'),
      );
      bloc.add(const ActivateIceEventSelfShield());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.errorNonce, 1);
      expect(
        bloc.state.errorMessage,
        'Нельзя активировать щит, пока вы заморожены',
      );
    });
  });
}
