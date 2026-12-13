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
import 'package:flutter/foundation.dart';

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
    on<ActivateIceEventAutoClick>(_onActivateAutoClick);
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
  bool _fatigueWarnedInStreak = false;
  final Map<int, DateTime> _recentActiveClickers = <int, DateTime>{};
  Timer? _leaderboardDebounceTimer;
  Timer? _autoClickTimer;
  int? _autoClickStepMs;
  DateTime? _lastLeaderboardRefresh;

  @visibleForTesting
  int? get currentAutoClickStepMs => _autoClickStepMs;

  static int computeAutoClickStepMs(int cooldownMs) {
    final effective =
        cooldownMs > 0 ? cooldownMs : IceEventInfo.defaultCooldownMs;
    return math.max(120, effective + 35);
  }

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
        if (nextEvent != null) {
          final threshold = (nextEvent.balance.fatigueLimitSeconds * 0.85)
              .floor();
          final me = nextEvent.me;
          if (me == null ||
              me.fatigueStreakSeconds < threshold ||
              me.isFatiguedAt(DateTime.now().toUtc().add(offset))) {
            _fatigueWarnedInStreak = false;
          }
        }

        emit(
          state.copyWith(
            isLoading: false,
            available: response.available,
            isAdmin: response.isAdmin,
            event: nextEvent,
            clearEvent: nextEvent == null,
            serverTimeOffset: offset,
            cooldownDurationMs:
                nextEvent?.effectiveCooldownMs ??
                IceEventInfo.defaultCooldownMs,
            hiddenByAdmin: isHidden && !response.available,
            clearError: true,
          ),
        );
        _syncAutoClickTimer();
      },
    );
  }

  Future<void> _onClicked(
    IceEventClicked event,
    Emitter<IceEventState> emit,
  ) async {
    final current = state.event;
    if (current == null || !current.isActive) return;
    final nowUtc = state.currentServerTime;
    if (current.me?.isFrozenAt(nowUtc) ?? false) return;
    if (current.me?.isFatiguedAt(nowUtc) ?? false) return;

    final now = DateTime.now();
    if (state.isClickInFlight) return;
    if (state.cooldownUntil != null && now.isBefore(state.cooldownUntil!)) {
      return;
    }

    final cooldownMs = current.effectiveCooldownMs;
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
          // 423: заморозка снежком или усталость — включаем оверлей без красного тоста
          final latest = state.event ?? current;
          final baseMe =
              latest.me ??
              const IceEventMe(
                userId: 0,
                clicks: 0,
                username: '',
                displayName: '',
              );
          if (failure.isFatigued) {
            _fatigueWarnedInStreak = false;
            final fallbackUntil = state.currentServerTime.add(
              Duration(
                milliseconds:
                    failure.remainingMs ??
                    (latest.balance.fatigueRestSeconds * 1000),
              ),
            );
            final fatiguedUntil = failure.fatiguedUntil ?? fallbackUntil;
            emit(
              state.copyWith(
                isClickInFlight: false,
                event: latest.copyWith(
                  me: baseMe.copyWith(fatiguedUntil: fatiguedUntil),
                ),
              ),
            );
            return;
          }
          final fallbackUntil = state.currentServerTime.add(
            Duration(
              milliseconds:
                  failure.remainingMs ?? (latest.balance.freezeSeconds * 1000),
            ),
          );
          final frozenUntil = failure.frozenUntil ?? fallbackUntil;
          emit(
            state.copyWith(
              isClickInFlight: false,
              event: latest.copyWith(
                me: baseMe.copyWith(
                  frozenUntil: frozenUntil,
                  frozenBy: failure.frozenBy,
                ),
              ),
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
            : latest.effectiveCooldownMs;
        final cooldownChanged = nextCooldownMs != latest.cooldownMs;
        final updatedMe = latest.me?.copyWith(
          clicks: clickResult.userClicks,
          snowballs: clickResult.snowballs,
          snowballProgress: clickResult.snowballProgress,
          clicksPerSnowball: clickResult.clicksPerSnowball,
          maxSnowballs: clickResult.maxSnowballs,
          fatigueStreakSeconds: clickResult.fatigueStreakSeconds,
          fatiguedUntil: clickResult.fatiguedUntil,
        );

        String? fatigueWarning;
        final threshold = (latest.balance.fatigueLimitSeconds * 0.85).floor();
        final streak = updatedMe?.fatigueStreakSeconds ?? 0;
        if (clickResult.fatiguedUntil != null || streak < threshold) {
          _fatigueWarnedInStreak = false;
        } else if (threshold > 0 &&
            streak >= threshold &&
            !_fatigueWarnedInStreak) {
          _fatigueWarnedInStreak = true;
          fatigueWarning =
              'Рука устаёт! Сделайте паузу ${latest.balance.fatigueBreakSeconds}с, иначе передышка на ${latest.balance.fatigueRestLabel}.';
        }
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
            statusNoticeMessage: fatigueWarning ?? state.statusNoticeMessage,
            statusNoticeNonce: fatigueWarning != null
                ? state.statusNoticeNonce + 1
                : state.statusNoticeNonce,
          ),
        );

        if (!_flyingClicksController.isClosed) {
          _flyingClicksController.add(
            IceEventFlyingClick(
              id: ++_clickSeq,
              isSelf: true,
              isCritical: event.isCritical,
              isAutoClick: event.isAutoClick,
              user: selfUser,
            ),
          );
        }

        if (clickResult.completed) {
          _stopAutoClickTimer();
          add(const LoadIceEventState(silent: true));
        } else {
          if (cooldownChanged) {
            _syncAutoClickTimer();
          }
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
        _syncAutoClickTimer();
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

        final balance = latest.balance;
        final String toastMessage;
        if (snowballResult.isShieldHit) {
          final reduced = snowballResult.reducedSeconds > 0
              ? snowballResult.reducedSeconds
              : balance.shieldReduceSeconds;
          toastMessage = snowballResult.shieldBroken
              ? 'Щит $targetName полностью пробит!'
              : '-$reducedс от щита $targetName!';
        } else if (snowballResult.extended || snowballResult.mode == 'extend') {
          final added = snowballResult.addedSeconds > 0
              ? snowballResult.addedSeconds
              : balance.extendFreezeSeconds;
          toastMessage = '+$addedс к заморозке $targetName!';
        } else {
          final freeze = snowballResult.freezeSeconds > 0
              ? snowballResult.freezeSeconds
              : balance.freezeSeconds;
          toastMessage =
              'Снежок попал в $targetName! Заморозка на $freezeс!';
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
        final added = shieldResult.addedSeconds > 0
            ? shieldResult.addedSeconds
            : latest.balance.selfShieldSeconds;
        final total = shieldResult.shieldSeconds > 0
            ? shieldResult.shieldSeconds
            : added;
        emit(
          state.copyWith(
            isActivatingShield: false,
            event: latest.copyWith(me: updatedMe),
            statusNoticeMessage: 'Защита продлена на +$addedс! (Щит: $totalс)',
            statusNoticeNonce: state.statusNoticeNonce + 1,
          ),
        );
      },
    );
  }

  Future<void> _onActivateAutoClick(
    ActivateIceEventAutoClick event,
    Emitter<IceEventState> emit,
  ) async {
    final current = state.event;
    if (current == null || !current.isActive || state.isActivatingAutoClick) {
      return;
    }

    emit(state.copyWith(isActivatingAutoClick: true, clearError: true));
    final result = await _repository.activateAutoClick(current.id);
    result.fold(
      (failure) {
        final latest = state.event ?? current;
        Map<dynamic, dynamic>? errMap;
        if (failure is RateLimitFailure) {
          errMap = failure.errors;
        } else if (failure is ConflictFailure) {
          errMap = failure.errors;
        }

        IceEventInfo? syncedEvent;
        if (errMap != null) {
          DateTime? parseUtc(dynamic v) {
            final s = v?.toString().trim();
            return (s == null || s.isEmpty) ? null : DateTime.tryParse(s)?.toUtc();
          }

          final syncedUntil = parseUtc(errMap['autoClickUntil']);
          final syncedCooldownUntil =
              parseUtc(errMap['autoClickCooldownUntil']) ??
              (() {
                final remSec = DataParser.parseInt(
                  errMap?['cooldownRemainingSeconds'],
                );
                return (remSec != null && remSec > 0)
                    ? state.currentServerTime.add(Duration(seconds: remSec))
                    : null;
              })();

          if (syncedUntil != null || syncedCooldownUntil != null) {
            final updatedMe = latest.me?.copyWith(
              autoClickUntil: syncedUntil,
              autoClickCooldownUntil: syncedCooldownUntil,
            );
            syncedEvent = latest.copyWith(me: updatedMe);
          }
        }

        emit(
          state.copyWith(
            isActivatingAutoClick: false,
            event: syncedEvent,
            errorMessage: failure.message,
            errorNonce: state.errorNonce + 1,
          ),
        );
        if (syncedEvent != null) {
          _syncAutoClickTimer();
        }
      },
      (autoResult) {
        final latest = state.event ?? current;
        final updatedMe = latest.me?.copyWith(
          snowballs: autoResult.snowballs,
          autoClickUntil: autoResult.autoClickUntil,
          autoClickCooldownUntil: autoResult.autoClickCooldownUntil,
        );
        final totalAuto = autoResult.autoClickSeconds > 0
            ? autoResult.autoClickSeconds
            : latest.balance.autoClickSeconds;
        final mins = totalAuto ~/ 60;
        final secs = (totalAuto % 60).toString().padLeft(2, '0');
        emit(
          state.copyWith(
            isActivatingAutoClick: false,
            event: latest.copyWith(me: updatedMe),
            statusNoticeMessage: 'Автокликер активен! (Осталось: $mins:$secs)',
            statusNoticeNonce: state.statusNoticeNonce + 1,
          ),
        );
        _syncAutoClickTimer();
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
        _stopAutoClickTimer();
        add(const LoadIceEventState(silent: true));
        return;

      case 'UPDATE':
        final current = state.event;
        if (current == null) return;
        final rawEvent = data['event'] is Map
            ? Map<String, dynamic>.from(data['event'] as Map)
            : null;
        final eventId = DataParser.parseInt(
          data['eventId'] ?? rawEvent?['id'],
        );
        if (eventId != null && eventId != current.id) return;

        final nextCooldownMs = DataParser.parseInt(
          data['cooldownMs'] ?? rawEvent?['cooldownMs'],
        );
        if (nextCooldownMs == null || nextCooldownMs <= 0) return;

        final now = DateTime.now();
        final maxAllowedUntil = now.add(Duration(milliseconds: nextCooldownMs));
        final adjustedCooldownUntil =
            (state.cooldownUntil != null &&
                state.cooldownUntil!.isAfter(maxAllowedUntil))
            ? maxAllowedUntil
            : state.cooldownUntil;

        emit(
          state.copyWith(
            event: current.copyWith(cooldownMs: nextCooldownMs),
            cooldownDurationMs: nextCooldownMs,
            cooldownUntil: adjustedCooldownUntil,
          ),
        );
        _syncAutoClickTimer();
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
        final freezeSeconds =
            DataParser.parseInt(data['freezeSeconds']) ??
            current.balance.freezeSeconds;
        final addedSeconds =
            DataParser.parseInt(data['addedSeconds']) ??
            (extended ? current.balance.extendFreezeSeconds : freezeSeconds);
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
        final reducedSeconds =
            DataParser.parseInt(data['reducedSeconds']) ??
            current.balance.shieldReduceSeconds;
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
        _stopAutoClickTimer();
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

  void _stopAutoClickTimer() {
    _autoClickTimer?.cancel();
    _autoClickTimer = null;
    _autoClickStepMs = null;
  }

  void _syncAutoClickTimer() {
    final ev = state.event;
    final autoUntil = ev?.me?.autoClickUntil;
    if (ev == null ||
        !ev.isActive ||
        state.hiddenByAdmin ||
        autoUntil == null ||
        !autoUntil.isAfter(state.currentServerTime)) {
      _stopAutoClickTimer();
      return;
    }

    final stepMs = computeAutoClickStepMs(ev.cooldownMs);
    if (_autoClickTimer != null &&
        _autoClickTimer!.isActive &&
        _autoClickStepMs == stepMs) {
      return;
    }

    _autoClickTimer?.cancel();
    _autoClickStepMs = stepMs;
    _autoClickTimer = Timer.periodic(Duration(milliseconds: stepMs), (_) {
      if (isClosed) {
        _stopAutoClickTimer();
        return;
      }
      final latest = state.event;
      final until = latest?.me?.autoClickUntil;
      final nowUtc = state.currentServerTime;
      if (latest == null ||
          !latest.isActive ||
          state.hiddenByAdmin ||
          until == null ||
          !until.isAfter(nowUtc)) {
        _stopAutoClickTimer();
        return;
      }
      if (latest.me?.isFrozenAt(nowUtc) ?? false) return;
      if (latest.me?.isFatiguedAt(nowUtc) ?? false) return;
      if (state.isClickInFlight) return;
      if (state.cooldownUntil != null &&
          DateTime.now().isBefore(state.cooldownUntil!)) {
        return;
      }
      add(const IceEventClicked(isAutoClick: true));
    });
  }

  @override
  Future<void> close() {
    _wsSubscription?.cancel();
    _leaderboardDebounceTimer?.cancel();
    _stopAutoClickTimer();
    _flyingClicksController.close();
    return super.close();
  }
}
