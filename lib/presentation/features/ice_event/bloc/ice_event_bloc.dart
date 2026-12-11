import 'dart:async';
import 'dart:math' as math;

import 'package:bloc/bloc.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/domain/models/ice_event.dart';
import 'package:disalive/domain/models/ws/ws_event.dart';
import 'package:disalive/domain/repositories/ice_event_repository.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

part 'ice_event_event.dart';
part 'ice_event_state.dart';

class IceEventBloc extends Bloc<IceEventEvent, IceEventState> {
  IceEventBloc(this._repository, this._wsEventBus)
    : super(const IceEventState()) {
    on<LoadIceEventState>(_onLoadState);
    on<IceEventClicked>(_onClicked);
    on<LoadIceEventLeaderboard>(_onLoadLeaderboard);
    on<EquipIceEventReward>(_onEquipReward);
    on<ThrowIceEventSnowball>(_onThrowSnowball);
    on<ActivateIceEventSelfShield>(_onActivateSelfShield);
    on<SetIceEventScreenOpen>(_onSetScreenOpen);
    on<AcknowledgeIceEventCompletion>(_onAcknowledgeCompletion);
    on<ClearIceEventFeedback>(_onClearFeedback);
    on<_IceEventWsReceived>(_onWsReceived);

    _wsSubscription = _wsEventBus.subscribeToTable(
      table: 'IceCubeEvent',
      onData: (wsEvent) => add(_IceEventWsReceived(wsEvent)),
    );
  }

  final IceEventRepository _repository;
  final WsEventBus _wsEventBus;
  StreamSubscription<WsEvent>? _wsSubscription;

  final _flyingClicksController =
      StreamController<IceEventFlyingClick>.broadcast();
  Stream<IceEventFlyingClick> get flyingClicksStream =>
      _flyingClicksController.stream;

  int _clickSeq = 0;
  final Map<int, DateTime> _recentActiveClickers = <int, DateTime>{};
  Timer? _leaderboardDebounceTimer;
  DateTime? _lastLeaderboardRefresh;

  static const Duration _activeWindow = Duration(seconds: 60);
  static const Duration _leaderboardDebounce = Duration(seconds: 5);

  Future<void> _onLoadState(
    LoadIceEventState event,
    Emitter<IceEventState> emit,
  ) async {
    if (!event.silent) {
      emit(state.copyWith(isLoading: true, clearError: true));
    }

    final result = await _repository.getState();
    result.fold(
      (failure) {
        emit(
          state.copyWith(
            isLoading: false,
            errorMessage: event.silent ? null : failure.message,
            errorNonce: event.silent ? state.errorNonce : state.errorNonce + 1,
          ),
        );
      },
      (response) {
        final offset = response.serverTime != null
            ? response.serverTime!.difference(DateTime.now().toUtc())
            : state.serverTimeOffset;
        final nextEvent = response.event;
        final isHidden = nextEvent == null || !nextEvent.isVisible;

        emit(
          state.copyWith(
            isLoading: false,
            available: response.available,
            isAdmin: response.isAdmin,
            event: nextEvent,
            clearEvent: nextEvent == null,
            serverTimeOffset: offset,
            cooldownDurationMs: nextEvent?.cooldownMs ?? 500,
            hiddenByAdmin: isHidden && !response.available,
            clearError: true,
          ),
        );
      },
    );
  }

  Future<void> _onClicked(
    IceEventClicked event,
    Emitter<IceEventState> emit,
  ) async {
    final current = state.event;
    if (current == null || !current.isActive) return;
    if (current.me?.isFrozenAt(state.currentServerTime) ?? false) return;

    final now = DateTime.now();
    if (state.isClickInFlight) return;
    if (state.cooldownUntil != null && now.isBefore(state.cooldownUntil!)) {
      return;
    }

    final cooldownMs = current.cooldownMs > 0 ? current.cooldownMs : 500;
    emit(
      state.copyWith(
        isClickInFlight: true,
        cooldownDurationMs: cooldownMs,
        cooldownUntil: now.add(Duration(milliseconds: cooldownMs)),
        clearError: true,
      ),
    );

    final result = await _repository.click(current.id);
    result.fold(
      (failure) {
        if (failure is RateLimitFailure) {
          // 429: тихо выдерживаем кулдаун без тоста ошибки
          final retryMs = (failure.retryAfterMs ?? cooldownMs).clamp(50, 10000);
          emit(
            state.copyWith(
              isClickInFlight: false,
              cooldownDurationMs: retryMs,
              cooldownUntil: DateTime.now().add(
                Duration(milliseconds: retryMs),
              ),
            ),
          );
          return;
        }
        if (failure is FrozenFailure) {
          // 423: пользователь заморожен — включаем оверлей без красного тоста
          final latest = state.event ?? current;
          final fallbackUntil = state.currentServerTime.add(
            Duration(milliseconds: failure.remainingMs ?? 15000),
          );
          final frozenUntil = failure.frozenUntil ?? fallbackUntil;
          final updatedMe =
              (latest.me ??
                      const IceEventMe(
                        userId: 0,
                        clicks: 0,
                        username: '',
                        displayName: '',
                      ))
                  .copyWith(
                    frozenUntil: frozenUntil,
                    frozenBy: failure.frozenBy,
                  );
          emit(
            state.copyWith(
              isClickInFlight: false,
              event: latest.copyWith(me: updatedMe),
            ),
          );
          return;
        }
        if (failure is ConflictFailure) {
          // 409: ивент уже завершён/истёк — перечитываем state.php
          emit(state.copyWith(isClickInFlight: false));
          add(const LoadIceEventState(silent: true));
          return;
        }
        emit(
          state.copyWith(
            isClickInFlight: false,
            errorMessage: failure.message,
            errorNonce: state.errorNonce + 1,
          ),
        );
      },
      (clickResult) {
        final latest = state.event ?? current;
        final nextCooldownMs = clickResult.cooldownMs > 0
            ? clickResult.cooldownMs
            : latest.cooldownMs;
        final updatedMe = latest.me?.copyWith(
          clicks: clickResult.userClicks,
          snowballs: clickResult.snowballs,
          snowballProgress: clickResult.snowballProgress,
          clicksPerSnowball: clickResult.clicksPerSnowball,
          maxSnowballs: clickResult.maxSnowballs,
        );
        final becameCompleted = clickResult.completed && !latest.isCompleted;

        final selfUser =
            clickResult.user ??
            (latest.me != null
                ? IceEventUser(
                    userId: latest.me!.userId,
                    username: latest.me!.username,
                    displayName: latest.me!.displayName,
                    pathImage: latest.me!.pathImage,
                    clicks: clickResult.userClicks,
                  )
                : null);

        if (selfUser != null && selfUser.userId > 0) {
          _recordActiveClicker(selfUser.userId);
        }

        final updatedEvent = latest.copyWith(
          totalClicks: math.max(latest.totalClicks, clickResult.totalClicks),
          targetClicks: clickResult.targetClicks,
          cooldownMs: nextCooldownMs,
          status: clickResult.completed
              ? IceEventStatus.completed
              : latest.status,
          winner: clickResult.winner ?? clickResult.podium?.first ?? latest.winner,
          podium: clickResult.podium ?? latest.podium,
          lastHitter: clickResult.completed
              ? (selfUser ?? latest.lastHitter)
              : latest.lastHitter,
          activeNow: math.max(latest.activeNow, _pruneActiveClickers()),
          me: updatedMe,
        );

        emit(
          state.copyWith(
            isClickInFlight: false,
            event: updatedEvent,
            cooldownDurationMs: nextCooldownMs,
            cooldownUntil: DateTime.now().add(
              Duration(milliseconds: nextCooldownMs),
            ),
            shouldPlayCompletionCutscene:
                becameCompleted || state.shouldPlayCompletionCutscene,
            earnedSnowballNonce: clickResult.earnedSnowball
                ? state.earnedSnowballNonce + 1
                : state.earnedSnowballNonce,
          ),
        );

        if (!_flyingClicksController.isClosed) {
          _flyingClicksController.add(
            IceEventFlyingClick(
              id: ++_clickSeq,
              isSelf: true,
              isCritical: event.isCritical,
              user: selfUser,
            ),
          );
        }

        if (clickResult.completed) {
          add(const LoadIceEventState(silent: true));
        } else {
          _scheduleLeaderboardRefresh();
        }
      },
    );
  }

  Future<void> _onLoadLeaderboard(
    LoadIceEventLeaderboard event,
    Emitter<IceEventState> emit,
  ) async {
    final current = state.event;
    if (current == null) return;

    if (event.loadMore) {
      if (!state.leaderboardHasMore || state.isLoadingMoreLeaderboard) return;
      emit(state.copyWith(isLoadingMoreLeaderboard: true));
    } else if (!event.silent) {
      emit(state.copyWith(isLoadingLeaderboard: true));
    }

    final targetPage = event.loadMore ? state.leaderboardPage + 1 : 1;
    final result = await _repository.getLeaderboard(
      eventId: current.id,
      page: targetPage,
      limit: 25,
    );

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            isLoadingLeaderboard: false,
            isLoadingMoreLeaderboard: false,
          ),
        );
      },
      (pageData) {
        _lastLeaderboardRefresh = DateTime.now();
        final mergedItems = event.loadMore
            ? [...state.leaderboardItems, ...pageData.items]
            : pageData.items;
        final updatedEvent = state.event?.copyWith(
          totalParticipants: pageData.totalParticipants,
          me: pageData.me ?? state.event?.me,
        );
        emit(
          state.copyWith(
            isLoadingLeaderboard: false,
            isLoadingMoreLeaderboard: false,
            leaderboardItems: mergedItems,
            leaderboardPage: pageData.page,
            leaderboardHasMore: pageData.hasMore,
            event: updatedEvent,
          ),
        );
      },
    );
  }

  Future<void> _onEquipReward(
    EquipIceEventReward event,
    Emitter<IceEventState> emit,
  ) async {
    final current = state.event;
    if (current == null || state.isEquipping) return;

    emit(state.copyWith(isEquipping: true, clearError: true));
    final result = await _repository.equipReward(current.id);
    result.fold(
      (failure) {
        emit(
          state.copyWith(
            isEquipping: false,
            errorMessage: failure.message,
            errorNonce: state.errorNonce + 1,
          ),
        );
      },
      (decoration) {
        emit(
          state.copyWith(
            isEquipping: false,
            equippedDecoration: decoration,
            equipSuccessNonce: state.equipSuccessNonce + 1,
          ),
        );
      },
    );
  }

  Future<void> _onThrowSnowball(
    ThrowIceEventSnowball event,
    Emitter<IceEventState> emit,
  ) async {
    final current = state.event;
    if (current == null || !current.isActive) return;
    if (state.throwingAtUserId != null) return;

    emit(
      state.copyWith(
        throwingAtUserId: event.targetUserId,
        clearError: true,
      ),
    );

    final result = await _repository.throwSnowball(
      eventId: current.id,
      targetUserId: event.targetUserId,
    );

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            clearThrowingAtUser: true,
            errorMessage: failure.message,
            errorNonce: state.errorNonce + 1,
          ),
        );
      },
      (snowballResult) {
        final latest = state.event ?? current;
        final updatedMe = latest.me?.copyWith(
          snowballs: snowballResult.attackerSnowballs,
        );
        final updatedItems = state.leaderboardItems.map((item) {
          if (item.userId != snowballResult.targetUserId) return item;
          if (snowballResult.isShieldHit) {
            return item.copyWith(
              shieldUntil: snowballResult.shieldUntil,
              clearShieldUntil:
                  snowballResult.shieldBroken ||
                  snowballResult.shieldUntil == null,
            );
          }
          return item.copyWith(
            frozenUntil: snowballResult.frozenUntil,
            shieldUntil: snowballResult.shieldUntil,
          );
        }).toList();

        final targetName =
            snowballResult.target?.effectiveName ??
            state.leaderboardItems
                .where((i) => i.userId == snowballResult.targetUserId)
                .map((i) => i.effectiveName)
                .firstOrNull ??
            'соперника';

        final String toastMessage;
        if (snowballResult.isShieldHit) {
          toastMessage = snowballResult.shieldBroken
              ? 'Щит $targetName полностью пробит!'
              : '-${snowballResult.reducedSeconds}с от щита $targetName!';
        } else if (snowballResult.extended || snowballResult.mode == 'extend') {
          toastMessage =
              '+${snowballResult.addedSeconds}с к заморозке $targetName!';
        } else {
          toastMessage =
              'Снежок попал в $targetName! Заморозка на ${snowballResult.freezeSeconds}с!';
        }

        emit(
          state.copyWith(
            clearThrowingAtUser: true,
            event: latest.copyWith(me: updatedMe),
            leaderboardItems: updatedItems,
            infoToastMessage: toastMessage,
            infoToastNonce: state.infoToastNonce + 1,
          ),
        );
      },
    );
  }

  Future<void> _onActivateSelfShield(
    ActivateIceEventSelfShield event,
    Emitter<IceEventState> emit,
  ) async {
    final current = state.event;
    if (current == null || !current.isActive || state.isActivatingShield) {
      return;
    }

    emit(state.copyWith(isActivatingShield: true, clearError: true));
    final result = await _repository.activateSelfShield(current.id);
    result.fold(
      (failure) {
        emit(
          state.copyWith(
            isActivatingShield: false,
            errorMessage: failure.message,
            errorNonce: state.errorNonce + 1,
          ),
        );
      },
      (shieldResult) {
        final latest = state.event ?? current;
        final updatedMe = latest.me?.copyWith(
          snowballs: shieldResult.snowballs,
          shieldUntil: shieldResult.shieldUntil,
        );
        emit(
          state.copyWith(
            isActivatingShield: false,
            event: latest.copyWith(me: updatedMe),
            statusNoticeMessage:
                'Защита продлена на +${shieldResult.addedSeconds}с! (Щит: ${shieldResult.shieldSeconds}с)',
            statusNoticeNonce: state.statusNoticeNonce + 1,
          ),
        );
      },
    );
  }

  void _onSetScreenOpen(
    SetIceEventScreenOpen event,
    Emitter<IceEventState> emit,
  ) {
    emit(state.copyWith(isScreenOpen: event.isOpen));
  }

  void _onAcknowledgeCompletion(
    AcknowledgeIceEventCompletion event,
    Emitter<IceEventState> emit,
  ) {
    if (!state.shouldPlayCompletionCutscene) return;
    emit(state.copyWith(shouldPlayCompletionCutscene: false));
  }

  void _onClearFeedback(
    ClearIceEventFeedback event,
    Emitter<IceEventState> emit,
  ) {
    emit(state.copyWith(clearError: true));
  }

  void _onWsReceived(
    _IceEventWsReceived event,
    Emitter<IceEventState> emit,
  ) {
    final data = event.wsEvent.data;
    final action = (data['nameAction'] ?? data['action'] ?? '')
        .toString()
        .toUpperCase()
        .trim();

    switch (action) {
      case 'CLICK':
        if (event.wsEvent.isSelf) return;
        final current = state.event;
        if (current == null) return;
        final eventId = DataParser.parseInt(data['eventId']);
        if (eventId != null && eventId != current.id) return;

        final totalClicks =
            DataParser.parseInt(data['totalClicks']) ?? current.totalClicks;
        final targetClicks =
            DataParser.parseInt(data['targetClicks']) ?? current.targetClicks;
        final rawUser = data['user'];
        final clickUser = rawUser is Map
            ? IceEventUser.fromMap(Map<String, dynamic>.from(rawUser))
            : null;
        if (clickUser != null && clickUser.userId > 0) {
          _recordActiveClicker(clickUser.userId);
        }
        final activeCount = math.max(
          current.activeNow,
          _pruneActiveClickers(),
        );

        emit(
          state.copyWith(
            event: current.copyWith(
              totalClicks: math.max(current.totalClicks, totalClicks),
              targetClicks: targetClicks,
              activeNow: activeCount,
            ),
          ),
        );

        if (state.isScreenOpen && !_flyingClicksController.isClosed) {
          _flyingClicksController.add(
            IceEventFlyingClick(
              id: ++_clickSeq,
              isSelf: false,
              isCritical: false,
              user: clickUser,
            ),
          );
        }
        _scheduleLeaderboardRefresh();
        return;

      case 'COMPLETE':
        final current = state.event;
        final totalClicks =
            DataParser.parseInt(data['totalClicks']) ??
            current?.totalClicks ??
            0;
        final targetClicks =
            DataParser.parseInt(data['targetClicks']) ??
            current?.targetClicks ??
            1000000;
        final rawPodium = data['podium'];
        final podium = rawPodium is Map
            ? IceEventPodium.fromMap(Map<String, dynamic>.from(rawPodium))
            : current?.podium;
        final rawWinner = data['winner'];
        final winner = rawWinner is Map
            ? IceEventUser.fromMap(Map<String, dynamic>.from(rawWinner))
            : (podium?.first ?? current?.winner);
        final rawUser = data['user'];
        final hitter = rawUser is Map
            ? IceEventUser.fromMap(Map<String, dynamic>.from(rawUser))
            : current?.lastHitter;

        final shouldPlay = current != null && !current.isCompleted;
        if (current != null) {
          emit(
            state.copyWith(
              event: current.copyWith(
                status: IceEventStatus.completed,
                totalClicks: math.max(current.totalClicks, totalClicks),
                targetClicks: targetClicks,
                winner: winner,
                podium: podium,
                lastHitter: hitter,
              ),
              shouldPlayCompletionCutscene:
                  shouldPlay || state.shouldPlayCompletionCutscene,
            ),
          );
        }
        add(const LoadIceEventState(silent: true));
        return;

      case 'START':
        emit(state.copyWith(hiddenByAdmin: false));
        add(const LoadIceEventState(silent: true));
        return;

      case 'STOP':
        add(const LoadIceEventState(silent: true));
        return;

      case 'FROZEN':
        final current = state.event;
        if (current == null) return;
        final eventId = DataParser.parseInt(data['eventId']);
        if (eventId != null && eventId != current.id) return;

        final rawAttacker = data['attacker'];
        final attacker = rawAttacker is Map
            ? IceEventUser.fromMap(Map<String, dynamic>.from(rawAttacker))
            : null;
        final rawFrozenUntil = data['frozenUntil']?.toString();
        final rawShieldUntil = data['shieldUntil']?.toString();
        final extended = DataParser.parseBool(data['extended']) ?? false;
        final freezeSeconds = DataParser.parseInt(data['freezeSeconds']) ?? 15;
        final addedSeconds =
            DataParser.parseInt(data['addedSeconds']) ??
            (extended ? 1 : freezeSeconds);
        final frozenUntil =
            (rawFrozenUntil != null
                ? DateTime.tryParse(rawFrozenUntil)?.toUtc()
                : null) ??
            state.currentServerTime.add(Duration(seconds: freezeSeconds));
        final shieldUntil = rawShieldUntil != null
            ? DateTime.tryParse(rawShieldUntil)?.toUtc()
            : null;

        final updatedMe =
            (current.me ??
                    const IceEventMe(
                      userId: 0,
                      clicks: 0,
                      username: '',
                      displayName: '',
                    ))
                .copyWith(
                  frozenUntil: frozenUntil,
                  shieldUntil: shieldUntil,
                  frozenBy: attacker?.effectiveName ?? 'Соперник',
                );

        emit(
          state.copyWith(
            event: current.copyWith(me: updatedMe),
            incomingFreezeNonce: state.incomingFreezeNonce + 1,
            incomingFreezeExtended: extended,
            incomingFreezeAddedSeconds: addedSeconds,
          ),
        );
        return;

      case 'SHIELD_HIT':
        final current = state.event;
        if (current == null) return;
        final eventId = DataParser.parseInt(data['eventId']);
        if (eventId != null && eventId != current.id) return;

        final rawAttacker = data['attacker'];
        final attacker = rawAttacker is Map
            ? IceEventUser.fromMap(Map<String, dynamic>.from(rawAttacker))
            : null;
        final attackerName = attacker?.effectiveName ?? 'Соперник';
        final rawShieldUntil = data['shieldUntil']?.toString();
        final shieldBroken = DataParser.parseBool(data['shieldBroken']) ?? false;
        final reducedSeconds = DataParser.parseInt(data['reducedSeconds']) ?? 3;
        final shieldUntil =
            (!shieldBroken &&
                rawShieldUntil != null &&
                rawShieldUntil.trim().isNotEmpty)
            ? DateTime.tryParse(rawShieldUntil)?.toUtc()
            : null;

        final updatedMe = current.me?.copyWith(
          shieldUntil: shieldUntil,
          clearShieldUntil: shieldBroken || shieldUntil == null,
        );

        final shieldMsg = shieldBroken
            ? '$attackerName полностью пробил ваш щит!'
            : '$attackerName сбил -$reducedSecondsс с вашего щита!';

        emit(
          state.copyWith(
            event: current.copyWith(me: updatedMe),
            infoToastMessage: shieldMsg,
            infoToastNonce: state.infoToastNonce + 1,
          ),
        );
        return;

      case 'HIDE':
        _leaderboardDebounceTimer?.cancel();
        emit(
          state.copyWith(
            hiddenByAdmin: true,
            available: false,
            clearEvent: true,
            shouldPlayCompletionCutscene: false,
            leaderboardItems: const [],
          ),
        );
        return;
    }
  }

  void _recordActiveClicker(int userId) {
    _recentActiveClickers[userId] = DateTime.now();
    _pruneActiveClickers();
  }

  int _pruneActiveClickers() {
    final cutoff = DateTime.now().subtract(_activeWindow);
    _recentActiveClickers.removeWhere((_, ts) => ts.isBefore(cutoff));
    return _recentActiveClickers.length;
  }

  void _scheduleLeaderboardRefresh() {
    if (!state.isScreenOpen || state.event == null) return;
    if (_leaderboardDebounceTimer?.isActive ?? false) return;

    final now = DateTime.now();
    final elapsed = _lastLeaderboardRefresh == null
        ? _leaderboardDebounce
        : now.difference(_lastLeaderboardRefresh!);
    final wait = elapsed >= _leaderboardDebounce
        ? _leaderboardDebounce
        : _leaderboardDebounce - elapsed;

    _leaderboardDebounceTimer = Timer(wait, () {
      if (!isClosed && state.isScreenOpen && state.event != null) {
        add(const LoadIceEventLeaderboard(silent: true));
      }
    });
  }

  @override
  Future<void> close() {
    _wsSubscription?.cancel();
    _leaderboardDebounceTimer?.cancel();
    _flyingClicksController.close();
    return super.close();
  }
}
