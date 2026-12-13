import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/domain/models/ice_event.dart';
import 'package:disalive/domain/models/ws/ws_event.dart';
import 'package:disalive/domain/repositories/ice_event_repository.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/features/ice_event/bloc/ice_event_bloc.dart';
import 'package:disalive/presentation/features/ice_event/services/ice_cube_sound_service.dart';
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
  Either<Failure, IceEventAutoClickResult>? autoClickResult;

  int getStateCalls = 0;
  int clickCalls = 0;
  int leaderboardCalls = 0;
  int lastLeaderboardPage = 0;
  int snowballCalls = 0;
  int selfShieldCalls = 0;
  int autoClickCalls = 0;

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

  @override
  Future<Either<Failure, IceEventAutoClickResult>> activateAutoClick(
    int eventId,
  ) async {
    autoClickCalls++;
    return autoClickResult ??
        Right(
          IceEventAutoClickResult(
            ok: true,
            eventId: eventId,
            autoClickUntil: DateTime.now().toUtc().add(
              const Duration(seconds: 300),
            ),
            autoClickCooldownUntil: DateTime.now().toUtc().add(
              const Duration(seconds: 600),
            ),
            autoClickSeconds: 300,
            cooldownSeconds: 600,
            addedSeconds: 300,
            cost: 0,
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

    test('parses IceCubeBalance defaults and custom server values', () {
      final defaultResp = IceEventStateResponse.fromMap(_sampleStateJson());
      expect(defaultResp.event!.balance.clicksPerSnowball, 25);
      expect(defaultResp.event!.balance.maxSnowballs, 3);
      expect(defaultResp.event!.balance.selfShieldSeconds, 25);
      expect(defaultResp.event!.balance.autoClickCost, 0);
      expect(defaultResp.event!.balance.autoClickSeconds, 300);
      expect(defaultResp.event!.balance.autoClickCooldownSeconds, 600);
      expect(defaultResp.event!.balance.autoClickDurationLabel, '5м');
      expect(defaultResp.event!.balance.fatigueLimitSeconds, 600);
      expect(defaultResp.event!.balance.fatigueRestSeconds, 300);
      expect(defaultResp.event!.balance.fatigueBreakSeconds, 30);
      expect(defaultResp.event!.balance.fatigueLimitLabel, '10м');
      expect(defaultResp.event!.balance.fatigueRestLabel, '5м');

      final customJson = _sampleStateJson();
      (customJson['event'] as Map<String, dynamic>)['balance'] = {
        'clicksPerSnowball': 15,
        'maxSnowballs': 5,
        'freezeSeconds': 20,
        'extendFreezeSeconds': 2,
        'shieldAfterFreezeSeconds': 60,
        'shieldReduceSeconds': 5,
        'selfShieldCost': 2,
        'selfShieldSeconds': 40,
        'autoClickCost': 0,
        'autoClickSeconds': 90,
        'autoClickCooldownSeconds': 420,
      };
      final customResp = IceEventStateResponse.fromMap(customJson);
      final b = customResp.event!.balance;
      expect(b.clicksPerSnowball, 15);
      expect(b.maxSnowballs, 5);
      expect(b.freezeSeconds, 20);
      expect(b.extendFreezeSeconds, 2);
      expect(b.shieldAfterFreezeSeconds, 60);
      expect(b.shieldReduceSeconds, 5);
      expect(b.selfShieldCost, 2);
      expect(b.selfShieldSeconds, 40);
      expect(b.autoClickCost, 0);
      expect(b.autoClickSeconds, 90);
      expect(b.autoClickCooldownSeconds, 420);
      expect(b.autoClickDurationLabel, '90с');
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

    test('activates auto-clicker, sends periodic clicks, and stops on HIDE', () async {
      // Short cooldown so timer ticks quickly in test
      final fastState = _sampleStateJson();
      (fastState['event'] as Map<String, dynamic>)['cooldownMs'] = 30;
      repo.stateResult = Right(IceEventStateResponse.fromMap(fastState));

      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      repo.clickResult = const Right(
        IceEventClickResult(
          ok: true,
          eventId: 5,
          totalClicks: 142001,
          targetClicks: 1000000,
          userClicks: 51,
          cooldownMs: 30,
          completed: false,
        ),
      );

      bloc.add(const ActivateIceEventAutoClick());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.autoClickCalls, 1);
      // Снежки больше не списываются (было 2 — осталось 2)
      expect(bloc.state.event?.me?.snowballs, 2);
      expect(bloc.state.event?.me?.autoClickUntil, isNotNull);
      expect(bloc.state.event?.me?.autoClickCooldownUntil, isNotNull);
      expect(
        bloc.state.statusNoticeMessage,
        'Автокликер активен! (Осталось: 5:00)',
      );

      // Wait for at least 1 automatic click tick (max(120, 30 + 35) = 120ms)
      await Future<void>.delayed(const Duration(milliseconds: 165));
      expect(repo.clickCalls, greaterThanOrEqualTo(1));

      // HIDE stops the auto-clicker immediately
      bus.dispatch(
        WsEvent(
          table: 'IceCubeEvent',
          action: ActionType.update,
          isSelf: false,
          data: {'nameAction': 'HIDE'},
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final clicksAfterHide = repo.clickCalls;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(repo.clickCalls, clicksAfterHide);
    });

    test('syncs autoClickCooldownUntil on 429 cooldown error', () async {
      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final cooldownUntil = DateTime.now().toUtc().add(
        const Duration(seconds: 240),
      );
      repo.autoClickResult = Left(
        RateLimitFailure(
          'Автокликер на перезарядке',
          errors: {
            'autoClickCooldownUntil': cooldownUntil.toIso8601String(),
            'cooldownRemainingSeconds': 240,
          },
        ),
      );

      bloc.add(const ActivateIceEventAutoClick());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.errorMessage, 'Автокликер на перезарядке');
      expect(bloc.state.event?.me?.autoClickCooldownUntil, cooldownUntil);
    });

    test('warns once at 85% fatigue streak and handles 423 FATIGUED silently', () async {
      final fastState = _sampleStateJson();
      (fastState['event'] as Map<String, dynamic>)['cooldownMs'] = 10;
      repo.stateResult = Right(IceEventStateResponse.fromMap(fastState));

      bloc.add(const LoadIceEventState());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // 85% of 600 = 510 -> warning emitted once
      repo.clickResult = const Right(
        IceEventClickResult(
          ok: true,
          eventId: 5,
          totalClicks: 142001,
          targetClicks: 1000000,
          userClicks: 51,
          cooldownMs: 10,
          completed: false,
          fatigueStreakSeconds: 515,
        ),
      );
      bloc.add(const IceEventClicked());
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(bloc.state.statusNoticeNonce, 1);
      expect(
        bloc.state.statusNoticeMessage,
        'Рука устаёт! Сделайте паузу 30с, иначе передышка на 5м.',
      );

      // Next click still above threshold -> warning does NOT repeat
      repo.clickResult = const Right(
        IceEventClickResult(
          ok: true,
          eventId: 5,
          totalClicks: 142002,
          targetClicks: 1000000,
          userClicks: 52,
          cooldownMs: 10,
          completed: false,
          fatigueStreakSeconds: 530,
        ),
      );
      bloc.add(const IceEventClicked());
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(bloc.state.statusNoticeNonce, 1);

      // HTTP 423 with reason == FATIGUED sets fatiguedUntil silently without error toast
      final restUntil = DateTime.now().toUtc().add(const Duration(minutes: 5));
      repo.clickResult = Left(
        FrozenFailure(
          'Передышка',
          reason: 'FATIGUED',
          fatiguedUntil: restUntil,
          remainingMs: 300000,
        ),
      );
      bloc.add(const IceEventClicked());
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(bloc.state.errorMessage, isNull);
      expect(bloc.state.errorNonce, 0);
      expect(bloc.state.event?.me?.fatiguedUntil, restUntil);

      // Further clicks are blocked locally while fatigued
      final clicksBefore = repo.clickCalls;
      bloc.add(const IceEventClicked());
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(repo.clickCalls, clicksBefore);
    });

    test(
      'dynamic cooldownMs defaults to 300ms, updates from click.php and WS UPDATE, and reschedules auto-clicker',
      () async {
        // Default fallback when cooldownMs omitted
        final fallbackEvent = IceEventInfo.fromMap({
          'id': 5,
          'title': 'Куб',
          'status': 'active',
          'targetClicks': 1000,
          'totalClicks': 10,
        });
        expect(fallbackEvent.cooldownMs, 300);
        expect(fallbackEvent.cooldownSecondsLabel, '0.3');
        expect(IceEventInfo.formatCooldownSeconds(500), '0.5');
        expect(IceEventInfo.formatCooldownSeconds(1000), '1');
        expect(IceEventInfo.formatCooldownSeconds(250), '0.25');
        expect(IceEventBloc.computeAutoClickStepMs(300), 335);
        expect(IceEventBloc.computeAutoClickStepMs(50), 120);
        expect(IceEventBloc.computeAutoClickStepMs(150), 185);

        final fallbackClick = IceEventClickResult.fromMap({
          'ok': true,
          'eventId': 5,
          'totalClicks': 11,
          'targetClicks': 1000,
          'userClicks': 1,
        });
        expect(fallbackClick.cooldownMs, 300);

        // Start with active auto-clicker at 300ms cooldown
        final autoUntil = DateTime.now().toUtc().add(
          const Duration(minutes: 5),
        );
        final stateJson = _sampleStateJson();
        final eventMap = stateJson['event'] as Map<String, dynamic>;
        eventMap['cooldownMs'] = 300;
        (eventMap['me'] as Map<String, dynamic>)['autoClickUntil'] =
            autoUntil.toIso8601String();
        repo.stateResult = Right(IceEventStateResponse.fromMap(stateJson));

        bloc.add(const LoadIceEventState());
        await Future<void>.delayed(const Duration(milliseconds: 25));

        expect(bloc.state.event?.cooldownMs, 300);
        expect(bloc.state.cooldownDurationMs, 300);
        expect(bloc.currentAutoClickStepMs, 335);

        // Server returns updated cooldownMs in click.php response -> updates state & auto-clicker step
        repo.clickResult = const Right(
          IceEventClickResult(
            ok: true,
            eventId: 5,
            totalClicks: 142001,
            targetClicks: 1000000,
            userClicks: 51,
            cooldownMs: 200,
            completed: false,
          ),
        );
        bloc.add(const IceEventClicked());
        await Future<void>.delayed(const Duration(milliseconds: 25));

        expect(bloc.state.event?.cooldownMs, 200);
        expect(bloc.state.cooldownDurationMs, 200);
        expect(bloc.currentAutoClickStepMs, 235);

        // WS UPDATE with cooldownMs instantly updates state & auto-clicker step
        bus.dispatch(
          WsEvent(
            table: 'IceCubeEvent',
            action: ActionType.update,
            isSelf: false,
            data: const {
              'nameAction': 'UPDATE',
              'eventId': 5,
              'cooldownMs': 150,
            },
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 25));

        expect(bloc.state.event?.cooldownMs, 150);
        expect(bloc.state.cooldownDurationMs, 150);
        expect(bloc.currentAutoClickStepMs, 185);

        // WS UPDATE with nested event.cooldownMs below 85ms clamps auto-clicker step to 120ms
        bus.dispatch(
          WsEvent(
            table: 'IceCubeEvent',
            action: ActionType.update,
            isSelf: false,
            data: const {
              'nameAction': 'UPDATE',
              'eventId': 5,
              'event': {'id': 5, 'cooldownMs': 60},
            },
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 25));

        expect(bloc.state.event?.cooldownMs, 60);
        expect(bloc.state.cooldownDurationMs, 60);
        expect(bloc.currentAutoClickStepMs, 120);
      },
    );
  });

  group('IceCubeSoundService WAV synthesis', () {
    test('generates valid non-silent RIFF PCM16 WAV buffers for all effects', () {
      final buffers = [
        IceCubeSoundService.buildHitWav(1),
        IceCubeSoundService.buildHitWav(12),
        IceCubeSoundService.buildCritWav(),
        IceCubeSoundService.buildMilestoneWav(),
        IceCubeSoundService.buildShatterWav(),
        IceCubeSoundService.buildSnowballThrowWav(),
        IceCubeSoundService.buildFreezeWav(),
      ];

      for (final wav in buffers) {
        expect(wav.length, greaterThan(44));
        // 'RIFF' header
        expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
        // 'WAVE' format
        expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
        // 'data' chunk
        expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');
        // Non-silent audio payload
        final hasSignal = wav.sublist(44).any((b) => b != 0);
        expect(hasSignal, isTrue);
      }
    });
  });
}
