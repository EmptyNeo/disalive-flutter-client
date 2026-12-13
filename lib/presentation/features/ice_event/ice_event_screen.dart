import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:disalive/domain/models/ice_event.dart';
import 'package:disalive/presentation/features/ice_event/bloc/ice_event_bloc.dart';
import 'package:disalive/presentation/features/ice_event/services/ice_cube_sound_service.dart';
import 'package:disalive/presentation/features/ice_event/widgets/ice_cube_painter.dart';
import 'package:disalive/presentation/features/ice_event/widgets/ice_event_leaderboard_tab.dart';
import 'package:disalive/presentation/features/ice_event/widgets/ice_event_victory_view.dart';
import 'package:disalive/presentation/features/ice_event/widgets/ice_glass_surface.dart';
import 'package:disalive/presentation/features/profile/bloc/profile_bloc.dart';
import 'package:disalive/presentation/widgets/animated_svg_decoration.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:disalive/presentation/widgets/winter/snowfall_overlay.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

class _FlyingClickAnim {
  _FlyingClickAnim({
    required this.click,
    required this.createdAt,
    required this.controlOffsetX,
  });

  final IceEventFlyingClick click;
  final DateTime createdAt;
  final double controlOffsetX;
}

class _ShardBurst {
  _ShardBurst({
    required this.createdAt,
    required this.origin,
    required this.isCritical,
    required this.seed,
  });

  final DateTime createdAt;
  final Offset origin;
  final bool isCritical;
  final int seed;
}

/// Главный экран новогоднего ивента «Ледяной куб».
class IceEventScreen extends StatefulWidget {
  const IceEventScreen({super.key});

  static Future<void> open(
    BuildContext context, {
    required IceEventBloc iceEventBloc,
    ProfileBloc? profileBloc,
  }) {
    return Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 340),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (routeContext, animation, secondaryAnimation) {
          Widget screen = BlocProvider<IceEventBloc>.value(
            value: iceEventBloc,
            child: const IceEventScreen(),
          );
          if (profileBloc != null) {
            screen = BlocProvider<ProfileBloc>.value(
              value: profileBloc,
              child: screen,
            );
          }
          return screen;
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.88, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  State<IceEventScreen> createState() => _IceEventScreenState();
}

class _IceEventScreenState extends State<IceEventScreen>
    with TickerProviderStateMixin {
  static const int _maxConcurrentFlyingClicks = 14;
  static const Duration _flyingDuration = Duration(milliseconds: 780);
  static const Duration _shardDuration = Duration(milliseconds: 620);

  int _selectedTab = 0; // 0 = Куб, 1 = Лидерборд
  late final AnimationController _ambientController;
  late final AnimationController _pressController;
  late final AnimationController _counterPulseController;
  late final AnimationController _incomingSnowballController;

  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _counterKey = GlobalKey();
  final GlobalKey _cubeKey = GlobalKey();

  StreamSubscription<IceEventFlyingClick>? _flyingSub;
  Timer? _countdownTimer;
  Timer? _weakSpotSpawnTimer;
  Timer? _weakSpotExpireTimer;
  Timer? _critBannerTimer;
  Timer? _snowballNoticeTimer;

  final List<_FlyingClickAnim> _flyingClicks = <_FlyingClickAnim>[];
  final List<_ShardBurst> _shardBursts = <_ShardBurst>[];
  final math.Random _rng = math.Random();

  // Серия ритмичных кликов («Морозный напор ×N», от 3 кликов)
  int _rhythmStreak = 0;
  DateTime? _lastClickAt;

  // Слабая «кристальная трещина» на 2.5с
  Offset? _weakSpotNormalized;
  bool _showCritBanner = false;
  String? _eventNoticeText;
  int? _lastMilestoneReached;

  late final IceEventBloc _bloc;
  final IceCubeSoundService _sound = IceCubeSoundService.instance;

  @override
  void initState() {
    super.initState();
    unawaited(_sound.init());
    _bloc = context.read<IceEventBloc>();
    _bloc.add(const SetIceEventScreenOpen(true));
    _bloc.add(const LoadIceEventState(silent: true));
    _bloc.add(const LoadIceEventLeaderboard(silent: true));

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
    _ambientController.addListener(_tickEffects);

    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );

    _counterPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );

    _incomingSnowballController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );

    _flyingSub = _bloc.flyingClicksStream.listen(_onFlyingClick);

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });

    _scheduleNextWeakSpot();
  }

  void _tickEffects() {
    if (!mounted) return;
    final now = DateTime.now();
    var removedFlying = false;
    _flyingClicks.removeWhere((item) {
      final done = now.difference(item.createdAt) >= _flyingDuration;
      if (done) removedFlying = true;
      return done;
    });
    if (removedFlying) {
      _counterPulseController.forward(from: 0.0);
    }
    _shardBursts.removeWhere(
      (b) => now.difference(b.createdAt) >= _shardDuration,
    );
  }

  void _onFlyingClick(IceEventFlyingClick click) {
    if (!mounted) return;
    if (click.isAutoClick && _selectedTab == 0) {
      _sound.playHit(1);
      _pressController.forward(from: 0.0).then((_) {
        if (mounted) _pressController.reverse();
      });
      if (_shardBursts.length >= 6) {
        _shardBursts.removeAt(0);
      }
      _shardBursts.add(
        _ShardBurst(
          createdAt: DateTime.now(),
          origin: const Offset(110, 110),
          isCritical: false,
          seed: _rng.nextInt(10000),
        ),
      );
    }
    if (_selectedTab != 0) return;
    if (_flyingClicks.length >= _maxConcurrentFlyingClicks) {
      _flyingClicks.removeAt(0);
    }
    final spread = (_rng.nextDouble() - 0.5) * 160;
    _flyingClicks.add(
      _FlyingClickAnim(
        click: click,
        createdAt: DateTime.now(),
        controlOffsetX: spread,
      ),
    );
  }

  void _scheduleNextWeakSpot() {
    _weakSpotSpawnTimer?.cancel();
    final delaySec = 5 + _rng.nextInt(5);
    _weakSpotSpawnTimer = Timer(Duration(seconds: delaySec), () {
      if (!mounted) return;
      final ev = _bloc.state.event;
      if (ev == null || !ev.isActive || _selectedTab != 0) {
        _scheduleNextWeakSpot();
        return;
      }
      setState(() {
        _weakSpotNormalized = Offset(
          0.25 + _rng.nextDouble() * 0.5,
          0.25 + _rng.nextDouble() * 0.5,
        );
      });
      _weakSpotExpireTimer?.cancel();
      _weakSpotExpireTimer = Timer(const Duration(milliseconds: 2500), () {
        if (!mounted) return;
        setState(() => _weakSpotNormalized = null);
        _scheduleNextWeakSpot();
      });
    });
  }

  void _handleCubeTap(TapDownDetails details, IceEventState state) {
    final ev = state.event;
    if (ev == null || !ev.isActive) return;
    final nowUtc = state.currentServerTime;
    if (ev.me?.isFrozenAt(nowUtc) ?? false) return;
    if (ev.me?.isFatiguedAt(nowUtc) ?? false) return;

    final now = DateTime.now();
    if (state.isClickInFlight) return;
    if (state.cooldownUntil != null && now.isBefore(state.cooldownUntil!)) {
      return;
    }

    // Проверка попадания в «кристальную трещину»
    var isCritical = false;
    final box = _cubeKey.currentContext?.findRenderObject() as RenderBox?;
    if (_weakSpotNormalized != null && box != null) {
      final size = box.size;
      final r = math.min(size.width, size.height) * 0.34;
      final spotPx = Offset(
        size.width * 0.5 + (_weakSpotNormalized!.dx - 0.5) * r * 1.15,
        size.height * 0.5 + (_weakSpotNormalized!.dy - 0.5) * r * 1.05,
      );
      if ((details.localPosition - spotPx).distance <= r * 0.45) {
        isCritical = true;
        _weakSpotExpireTimer?.cancel();
        _weakSpotNormalized = null;
        _showCritBanner = true;
        _critBannerTimer?.cancel();
        _critBannerTimer = Timer(const Duration(milliseconds: 1400), () {
          if (mounted) setState(() => _showCritBanner = false);
        });
        _scheduleNextWeakSpot();
      }
    }

    // Серия ритмичных кликов
    if (_lastClickAt != null &&
        now.difference(_lastClickAt!).inMilliseconds <= 1500) {
      _rhythmStreak++;
    } else {
      _rhythmStreak = 1;
    }
    _lastClickAt = now;

    // Хаптика + звук + сжатие куба + разлёт осколков
    if (isCritical) {
      HapticFeedback.heavyImpact();
      _sound.playCrit();
    } else {
      HapticFeedback.lightImpact();
      _sound.playHit(_rhythmStreak);
    }
    _pressController.forward(from: 0.0).then((_) {
      if (mounted) _pressController.reverse();
    });

    if (_shardBursts.length >= 6) {
      _shardBursts.removeAt(0);
    }
    _shardBursts.add(
      _ShardBurst(
        createdAt: now,
        origin: details.localPosition,
        isCritical: isCritical,
        seed: _rng.nextInt(10000),
      ),
    );

    _bloc.add(IceEventClicked(isCritical: isCritical));
    setState(() {});
  }

  Offset? _localCenterOf(GlobalKey key) {
    final stackBox =
        _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final targetBox = key.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || targetBox == null || !targetBox.attached) {
      return null;
    }
    final global = targetBox.localToGlobal(
      Offset(targetBox.size.width / 2, targetBox.size.height / 2),
    );
    return stackBox.globalToLocal(global);
  }

  @override
  void dispose() {
    _bloc.add(const SetIceEventScreenOpen(false));
    _flyingSub?.cancel();
    _countdownTimer?.cancel();
    _weakSpotSpawnTimer?.cancel();
    _weakSpotExpireTimer?.cancel();
    _critBannerTimer?.cancel();
    _snowballNoticeTimer?.cancel();
    _ambientController.removeListener(_tickEffects);
    _ambientController.dispose();
    _pressController.dispose();
    _counterPulseController.dispose();
    _incomingSnowballController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<IceEventBloc, IceEventState>(
          listenWhen: (prev, curr) =>
              !prev.hiddenByAdmin && curr.hiddenByAdmin,
          listener: (context, state) {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
          },
        ),
        BlocListener<IceEventBloc, IceEventState>(
          listenWhen: (prev, curr) =>
              prev.equipSuccessNonce != curr.equipSuccessNonce,
          listener: (context, state) {
            final decoration = state.equippedDecoration;
            final profileBloc = _tryReadProfileBloc(context);
            if (profileBloc != null && decoration != null) {
              final pState = profileBloc.state;
              if (pState is ProfileLoaded) {
                profileBloc.add(
                  UpdateCurrentUser(
                    pState.user.copyWith(
                      fkAvatarDecoration: decoration.id,
                      avatarDecoration: decoration,
                    ),
                  ),
                );
              }
            }
            CustomToast.open(
              context: context,
              color: CupertinoColors.activeGreen,
              icon: CupertinoIcons.checkmark_circle_fill,
              message: decoration != null
                  ? 'Украшение «${decoration.name}» надето!'
                  : 'Награда надета в профиль!',
            );
          },
        ),
        BlocListener<IceEventBloc, IceEventState>(
          listenWhen: (prev, curr) =>
              !prev.shouldPlayCompletionCutscene &&
              curr.shouldPlayCompletionCutscene,
          listener: (context, state) {
            _sound.playShatter();
          },
        ),
        BlocListener<IceEventBloc, IceEventState>(
          listenWhen: (prev, curr) =>
              prev.event?.totalClicks != curr.event?.totalClicks &&
              curr.event != null,
          listener: (context, state) {
            final pct = state.event!.computedPercent;
            const milestones = [10, 25, 50, 75, 90];
            var reached = 0;
            for (final m in milestones) {
              if (pct >= m) reached = m;
            }
            if (_lastMilestoneReached != null &&
                reached > _lastMilestoneReached!) {
              _sound.playMilestone();
            }
            _lastMilestoneReached = reached;
          },
        ),
        BlocListener<IceEventBloc, IceEventState>(
          listenWhen: (prev, curr) =>
              prev.earnedSnowballNonce != curr.earnedSnowballNonce,
          listener: (context, state) {
            HapticFeedback.lightImpact();
            _sound.playMilestone();
            _showEventNotice(
              'Вы получили снежок! Бросьте его в соперника в лидерборде',
            );
          },
        ),
        BlocListener<IceEventBloc, IceEventState>(
          listenWhen: (prev, curr) =>
              prev.statusNoticeNonce != curr.statusNoticeNonce &&
              curr.statusNoticeMessage != null,
          listener: (context, state) {
            HapticFeedback.lightImpact();
            _sound.playMilestone();
            _showEventNotice(state.statusNoticeMessage!);
          },
        ),
        BlocListener<IceEventBloc, IceEventState>(
          listenWhen: (prev, curr) =>
              prev.incomingFreezeNonce != curr.incomingFreezeNonce,
          listener: (context, state) {
            _sound.playFreeze();
            if (state.incomingFreezeExtended) {
              HapticFeedback.lightImpact();
            } else {
              HapticFeedback.heavyImpact();
            }
            _incomingSnowballController.forward(from: 0.0).whenComplete(() {
              if (!mounted) return;
              _shardBursts.add(
                _ShardBurst(
                  createdAt: DateTime.now(),
                  origin: const Offset(110, 110),
                  isCritical: !state.incomingFreezeExtended,
                  seed: _rng.nextInt(10000),
                ),
              );
              setState(() {});
            });
          },
        ),
        BlocListener<IceEventBloc, IceEventState>(
          listenWhen: (prev, curr) =>
              prev.infoToastNonce != curr.infoToastNonce &&
              curr.infoToastMessage != null,
          listener: (context, state) {
            CustomToast.open(
              context: context,
              color: IceEventPalette.iceCyan,
              icon: CupertinoIcons.snow,
              message: state.infoToastMessage!,
            );
          },
        ),
        BlocListener<IceEventBloc, IceEventState>(
          listenWhen: (prev, curr) =>
              prev.errorNonce != curr.errorNonce && curr.errorMessage != null,
          listener: (context, state) {
            CustomToast.open(
              context: context,
              message: state.errorMessage!,
            );
          },
        ),
      ],
      child: BlocBuilder<IceEventBloc, IceEventState>(
        builder: (context, state) {
          final event = state.event;

          return CupertinoPageScaffold(
            backgroundColor: IceEventPalette.bgTop,
            child: Stack(
              key: _stackKey,
              children: [
                // Холодный зимний градиентный фон
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          IceEventPalette.bgTop,
                          IceEventPalette.bgMid,
                          IceEventPalette.bgBottom,
                        ],
                      ),
                    ),
                  ),
                ),
                // Лёгкий падающий снег на фоне
                const Positioned.fill(
                  child: SnowfallOverlay(enabled: true, flakeCount: 28),
                ),
                SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                        child: event == null
                            ? const Center(
                                child: CupertinoActivityIndicator(
                                  color: IceEventPalette.iceHighlight,
                                ),
                              )
                            : Column(
                                children: [
                                  _buildHeader(context, state, event),
                                  const SizedBox(height: 12),
                                  _buildSegmentedControl(),
                                  const SizedBox(height: 12),
                                  Expanded(
                                    child: _selectedTab == 0
                                        ? (event.isCompleted
                                              ? IceEventVictoryView(
                                                  event: event,
                                                  playCutscene: state
                                                      .shouldPlayCompletionCutscene,
                                                  isEquipping:
                                                      state.isEquipping,
                                                  onEquipTap: () => _bloc.add(
                                                    const EquipIceEventReward(),
                                                  ),
                                                  onCutsceneFinished: () =>
                                                      _bloc.add(
                                                        const AcknowledgeIceEventCompletion(),
                                                      ),
                                                )
                                              : _buildCubeTab(state, event))
                                        : IceEventLeaderboardTab(
                                            state: state,
                                            onLoadMore: () => _bloc.add(
                                              const LoadIceEventLeaderboard(
                                                loadMore: true,
                                              ),
                                            ),
                                            onRefresh: () => _bloc.add(
                                              const LoadIceEventLeaderboard(),
                                            ),
                                            onThrowSnowball: (targetUserId) {
                                              _sound.playSnowballThrow();
                                              _bloc.add(
                                                ThrowIceEventSnowball(
                                                  targetUserId,
                                                ),
                                              );
                                            },
                                          ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
                // Real-time слой вылетающих аватаров +1 по дуге Безье в счётчик
                if (_selectedTab == 0)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _ambientController,
                        builder: (context, _) => _buildFlyingClicksLayer(),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showEventNotice(String text) {
    setState(() => _eventNoticeText = text);
    _snowballNoticeTimer?.cancel();
    _snowballNoticeTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _eventNoticeText = null);
      }
    });
  }

  ProfileBloc? _tryReadProfileBloc(BuildContext context) {
    try {
      return context.read<ProfileBloc>();
    } catch (_) {
      return null;
    }
  }

  Widget _buildHeader(
    BuildContext context,
    IceEventState state,
    IceEventInfo event,
  ) {
    final countdown = event.isCompleted
        ? 'Завершён'
        : IceEventFormatting.formatCountdown(
            event.endsAt,
            state.currentServerTime,
          );

    return IceGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: 20,
      showCornerFrost: true,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _HeaderPill(
                      icon: CupertinoIcons.clock,
                      text: countdown,
                    ),
                    _HeaderPill(
                      icon: CupertinoIcons.person_2_fill,
                      text: '${event.activeNow} бьют лёд',
                      accent: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<bool>(
            valueListenable: _sound.mutedNotifier,
            builder: (context, isMuted, _) {
              return GestureDetector(
                key: const ValueKey('ice_event_sound_toggle_btn'),
                onTap: () => unawaited(_sound.toggleMuted()),
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: IceEventPalette.iceHighlight.withValues(alpha: 0.14),
                    border: Border.all(
                      color: IceEventPalette.iceHighlight.withValues(
                        alpha: 0.3,
                      ),
                    ),
                  ),
                  child: Icon(
                    isMuted
                        ? CupertinoIcons.volume_off
                        : CupertinoIcons.volume_up,
                    size: 16,
                    color: isMuted
                        ? IceEventPalette.iceHighlight.withValues(alpha: 0.55)
                        : IceEventPalette.iceHighlight,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          GestureDetector(
            key: const ValueKey('ice_event_close_btn'),
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: IceEventPalette.iceHighlight.withValues(alpha: 0.14),
                border: Border.all(
                  color: IceEventPalette.iceHighlight.withValues(alpha: 0.3),
                ),
              ),
              child: const Icon(
                CupertinoIcons.xmark,
                size: 16,
                color: IceEventPalette.iceHighlight,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedControl() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: IceEventPalette.iceHighlight.withValues(alpha: 0.10),
            border: Border.all(
              color: IceEventPalette.iceHighlight.withValues(alpha: 0.24),
            ),
          ),
          child: Row(
            children: [
              _SegmentButton(
                label: 'Куб',
                icon: CupertinoIcons.cube_fill,
                selected: _selectedTab == 0,
                onTap: () => setState(() => _selectedTab = 0),
              ),
              _SegmentButton(
                label: 'Лидерборд',
                icon: CupertinoIcons.chart_bar_alt_fill,
                selected: _selectedTab == 1,
                onTap: () {
                  setState(() => _selectedTab = 1);
                  _bloc.add(const LoadIceEventLeaderboard(silent: true));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCubeTab(IceEventState state, IceEventInfo event) {
    final pct = event.computedPercent;
    final stage = IceEventFormatting.stageTitle(pct, event.isCompleted);
    final dateRange = IceEventFormatting.formatDateRange(
      event.startedAt,
      event.endsAt,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          // Стадия разрушения + бейдж серии ритма
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: IceEventPalette.iceCyan.withValues(alpha: 0.16),
                  border: Border.all(
                    color: IceEventPalette.iceCyan.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  stage,
                  style: const TextStyle(
                    color: IceEventPalette.iceHighlight,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              if (_rhythmStreak >= 3) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: IceEventPalette.gold.withValues(alpha: 0.2),
                    border: Border.all(
                      color: IceEventPalette.gold.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        CupertinoIcons.bolt_fill,
                        size: 13,
                        color: IceEventPalette.goldLight,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Морозный напор ×$_rhythmStreak',
                        style: const TextStyle(
                          color: IceEventPalette.goldLight,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          // Стеклянный счётчик с прогресс-баром и вехами
          AnimatedBuilder(
            animation: _counterPulseController,
            builder: (context, child) {
              final scale =
                  1.0 +
                  math.sin(_counterPulseController.value * math.pi) * 0.025;
              return Transform.scale(scale: scale, child: child);
            },
            child: IceGlassCard(
              key: _counterKey,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        IceEventFormatting.formatNumber(event.totalClicks),
                        style: const TextStyle(
                          color: Color(0xFFFFFFFF),
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'из ${IceEventFormatting.formatNumber(event.targetClicks)}',
                        style: TextStyle(
                          color: IceEventPalette.iceHighlight.withValues(
                            alpha: 0.7,
                          ),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _IceProgressBarWithMilestones(
                    progress: event.computedProgress,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${pct.toStringAsFixed(2)}%',
                        style: const TextStyle(
                          color: IceEventPalette.iceCyan,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                          decoration: TextDecoration.none,
                        ),
                      ),
                      Text(
                        'Осталось: ${IceEventFormatting.formatNumber(event.remainingClicks)}',
                        style: TextStyle(
                          color: IceEventPalette.iceHighlight.withValues(
                            alpha: 0.78,
                          ),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Панель снежков рядом со счётчиком
          if (event.me != null && event.isActive) ...[
            _SnowballPanel(
              me: event.me!,
              balance: event.balance,
              nowUtc: state.currentServerTime,
              isEventActive: event.isActive,
              isActivatingShield: state.isActivatingShield,
              isActivatingAutoClick: state.isActivatingAutoClick,
              onOpenLeaderboard: () {
                setState(() => _selectedTab = 1);
                _bloc.add(const LoadIceEventLeaderboard(silent: true));
              },
              onActivateShield: () =>
                  _bloc.add(const ActivateIceEventSelfShield()),
              onActivateAutoClick: () =>
                  _bloc.add(const ActivateIceEventAutoClick()),
            ),
            if (_eventNoticeText != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: IceEventPalette.iceCyan.withValues(alpha: 0.22),
                  border: Border.all(
                    color: IceEventPalette.iceHighlight.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  _eventNoticeText!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: IceEventPalette.iceHighlight,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
          ] else
            const SizedBox(height: 12),
          // Интерактивный ледяной куб + оверлей заморозки + прилёт снежка
          SizedBox(
            height: 230,
            child: Stack(
              alignment: Alignment.center,
              children: [
                IgnorePointer(
                  ignoring:
                      event.isActive &&
                      ((event.me?.isFrozenAt(state.currentServerTime) ??
                              false) ||
                          (event.me?.isFatiguedAt(state.currentServerTime) ??
                              false)),
                  child: GestureDetector(
                    key: const ValueKey('ice_event_interactive_cube'),
                    onTapDown: (d) => _handleCubeTap(d, state),
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _ambientController,
                        _pressController,
                      ]),
                      builder: (context, _) {
                        final now = DateTime.now();
                        double cooldownFrac = 0.0;
                        if (state.cooldownUntil != null &&
                            now.isBefore(state.cooldownUntil!)) {
                          final remMs = state.cooldownUntil!
                              .difference(now)
                              .inMilliseconds;
                          cooldownFrac = (remMs /
                                  math.max(1, state.cooldownDurationMs))
                              .clamp(0.0, 1.0);
                        }
                        final scale = 1.0 - _pressController.value * 0.075;
                        return Transform.scale(
                          scale: scale,
                          child: SizedBox(
                            key: _cubeKey,
                            width: 220,
                            height: 220,
                            child: CustomPaint(
                              painter: IceCubePainter(
                                progressPercent: pct,
                                floatPhase:
                                    _ambientController.value * math.pi * 2,
                                cooldownFraction: cooldownFrac,
                                showCooldownRing: true,
                                weakSpotNormalized: _weakSpotNormalized,
                                weakSpotPulse: _ambientController.value,
                              ),
                              foregroundPainter: _ShardBurstPainter(
                                bursts: _shardBursts,
                                now: now,
                                duration: _shardDuration,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                // Анимация прилетающего снежка от соперника
                AnimatedBuilder(
                  animation: _incomingSnowballController,
                  builder: (context, _) {
                    if (!_incomingSnowballController.isAnimating) {
                      return const SizedBox.shrink();
                    }
                    final t = Curves.easeInCubic.transform(
                      _incomingSnowballController.value,
                    );
                    final dx = lerpDouble(150, 0, t)!;
                    final dy = lerpDouble(-90, 0, t)! - math.sin(t * math.pi) * 28;
                    final scale = lerpDouble(0.55, 1.35, t)!;
                    return IgnorePointer(
                      child: Transform.translate(
                        offset: Offset(dx, dy),
                        child: Transform.scale(
                          scale: scale,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const RadialGradient(
                                center: Alignment(-0.3, -0.3),
                                colors: [
                                  Color(0xFFFFFFFF),
                                  IceEventPalette.iceHighlight,
                                  IceEventPalette.iceCyan,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: IceEventPalette.iceHighlight
                                      .withValues(alpha: 0.8),
                                  blurRadius: 14,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                // Матовый оверлей заморозки или янтарный оверлей передышки поверх куба
                if (event.isActive &&
                    (event.me?.isFrozenAt(state.currentServerTime) ?? false))
                  _FrozenCubeOverlay(
                    frozenBy: event.me?.frozenBy,
                    remainingSeconds: event.me!.frozenUntil!
                        .difference(state.currentServerTime)
                        .inSeconds
                        .clamp(1, 999),
                    extended: state.incomingFreezeExtended,
                    addedSeconds: state.incomingFreezeAddedSeconds,
                  )
                else if (event.isActive &&
                    (event.me?.isFatiguedAt(state.currentServerTime) ?? false))
                  _FatiguedCubeOverlay(
                    limitLabel: event.balance.fatigueLimitLabel,
                    remainingSeconds: event.me!.fatiguedUntil!
                        .difference(state.currentServerTime)
                        .inSeconds
                        .clamp(1, 9999),
                  ),
                if (_showCritBanner)
                  Positioned(
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0284C7), Color(0xFF06B6D4)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: IceEventPalette.iceCyan.withValues(
                              alpha: 0.6,
                            ),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.sparkles,
                            size: 14,
                            color: Color(0xFFFFFFFF),
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Критическое попадание!',
                            style: TextStyle(
                              color: Color(0xFFFFFFFF),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Text(
            event.isExpired
                ? 'Время события истекло'
                : 'Нажимайте на ледяной куб, чтобы расколоть его вместе!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: IceEventPalette.iceHighlight.withValues(alpha: 0.72),
              fontSize: 12,
              decoration: TextDecoration.none,
            ),
          ),
          if (event.isActive) ...[
            const SizedBox(height: 4),
            Text(
              '1 клик раз в ${event.cooldownSecondsLabel} сек',
              key: const ValueKey('ice_event_cooldown_hint'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: IceEventPalette.iceCyan.withValues(alpha: 0.85),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.none,
              ),
            ),
          ],
          const SizedBox(height: 14),
          // 4 стеклянные карточки наград сеткой 2×2
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _RewardInfoCard(
                  badgeLabel: 'Всем участникам',
                  title:
                      event.rewards.participantBadge?.name ??
                      'Покоритель льда',
                  subtitle:
                      event.rewards.participantDecoration?.name ??
                      'Новогодняя шапка',
                  decorationUrl:
                      event.rewards.participantDecoration?.imageUrl,
                  badgeUrl: event.rewards.participantBadge?.imageUrl,
                  dateRange: dateRange,
                  tier: _RewardTier.participant,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _RewardInfoCard(
                  badgeLabel: '1 место · Золото',
                  title:
                      event.rewards.uniqueBadge?.name ??
                      'Легенда ледяного куба',
                  subtitle:
                      event.rewards.uniqueDecoration?.name ??
                      'Легендарная шапка',
                  decorationUrl: event.rewards.uniqueDecoration?.imageUrl,
                  badgeUrl: event.rewards.uniqueBadge?.imageUrl,
                  dateRange: dateRange,
                  tier: _RewardTier.gold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _RewardInfoCard(
                  badgeLabel: '2 место · Серебро',
                  title:
                      event.rewards.silverBadge?.name ?? 'Серебряный значок',
                  subtitle:
                      event.rewards.silverDecoration?.name ??
                      'Серебряная шапка',
                  decorationUrl: event.rewards.silverDecoration?.imageUrl,
                  badgeUrl: event.rewards.silverBadge?.imageUrl,
                  dateRange: dateRange,
                  tier: _RewardTier.silver,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _RewardInfoCard(
                  badgeLabel: '3 место · Бронза',
                  title:
                      event.rewards.bronzeBadge?.name ?? 'Бронзовый значок',
                  subtitle:
                      event.rewards.bronzeDecoration?.name ??
                      'Бронзовая шапка',
                  decorationUrl: event.rewards.bronzeDecoration?.imageUrl,
                  badgeUrl: event.rewards.bronzeBadge?.imageUrl,
                  dateRange: dateRange,
                  tier: _RewardTier.bronze,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFlyingClicksLayer() {
    if (_flyingClicks.isEmpty) return const SizedBox.shrink();
    final start = _localCenterOf(_cubeKey);
    final end = _localCenterOf(_counterKey);
    if (start == null || end == null) return const SizedBox.shrink();

    final now = DateTime.now();
    final children = <Widget>[];
    for (final item in _flyingClicks) {
      final t = (now.difference(item.createdAt).inMilliseconds /
              _flyingDuration.inMilliseconds)
          .clamp(0.0, 1.0);
      if (t >= 1.0) continue;

      final curvedT = Curves.easeInOutCubic.transform(t);
      final control = Offset(
        (start.dx + end.dx) * 0.5 + item.controlOffsetX,
        math.min(start.dy, end.dy) - 42,
      );
      final omt = 1.0 - curvedT;
      final x =
          omt * omt * start.dx +
          2 * omt * curvedT * control.dx +
          curvedT * curvedT * end.dx;
      final y =
          omt * omt * start.dy +
          2 * omt * curvedT * control.dy +
          curvedT * curvedT * end.dy;

      final opacity = t < 0.15
          ? t / 0.15
          : (t > 0.8 ? (1.0 - t) / 0.2 : 1.0);
      final scale = 0.85 + math.sin(t * math.pi) * 0.22;

      children.add(
        Positioned(
          left: x - 34,
          top: y - 15,
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: scale,
              child: Container(
                padding: const EdgeInsets.fromLTRB(4, 3, 8, 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: item.click.isCritical
                      ? const Color(0xFF0284C7).withValues(alpha: 0.92)
                      : IceEventPalette.bgMid.withValues(alpha: 0.88),
                  border: Border.all(
                    color: item.click.isCritical
                        ? IceEventPalette.goldLight
                        : IceEventPalette.iceCyan.withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BuildAvatar(
                      url: item.click.user?.avatarUrl,
                      wh: 22,
                      size: 12,
                    ),
                    const SizedBox(width: 5),
                    const Text(
                      '+1',
                      style: TextStyle(
                        color: Color(0xFFFFFFFF),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Stack(children: children);
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({
    required this.icon,
    required this.text,
    this.accent = false,
  });

  final IconData icon;
  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: accent
            ? IceEventPalette.iceCyan.withValues(alpha: 0.18)
            : IceEventPalette.iceHighlight.withValues(alpha: 0.10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: accent
                ? IceEventPalette.iceCyan
                : IceEventPalette.iceHighlight.withValues(alpha: 0.85),
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: IceEventPalette.iceHighlight,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: selected
                ? LinearGradient(
                    colors: [
                      IceEventPalette.iceCyan.withValues(alpha: 0.34),
                      IceEventPalette.iceDeep.withValues(alpha: 0.42),
                    ],
                  )
                : null,
            border: selected
                ? Border.all(
                    color: IceEventPalette.iceHighlight.withValues(alpha: 0.45),
                  )
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected
                    ? const Color(0xFFFFFFFF)
                    : IceEventPalette.iceHighlight.withValues(alpha: 0.65),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? const Color(0xFFFFFFFF)
                      : IceEventPalette.iceHighlight.withValues(alpha: 0.7),
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IceProgressBarWithMilestones extends StatelessWidget {
  const _IceProgressBarWithMilestones({required this.progress});

  final double progress;
  static const _milestones = [0.10, 0.25, 0.50, 0.75, 0.90];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final clamped = progress.clamp(0.0, 1.0);
        return SizedBox(
          height: 12,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 10,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: IceEventPalette.iceHighlight.withValues(alpha: 0.12),
                  border: Border.all(
                    color: IceEventPalette.iceHighlight.withValues(alpha: 0.2),
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: w * clamped,
                height: 10,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  gradient: const LinearGradient(
                    colors: [
                      IceEventPalette.iceDeep,
                      IceEventPalette.iceCyan,
                      IceEventPalette.iceHighlight,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: IceEventPalette.iceCyan.withValues(alpha: 0.55),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
              for (final m in _milestones)
                Positioned(
                  left: (w * m - 1).clamp(0.0, w - 2),
                  child: Container(
                    width: 2,
                    height: 10,
                    color: clamped >= m
                        ? const Color(0xFFFFFFFF).withValues(alpha: 0.85)
                        : IceEventPalette.iceHighlight.withValues(alpha: 0.3),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

enum _RewardTier { participant, gold, silver, bronze }

class _RewardInfoCard extends StatelessWidget {
  const _RewardInfoCard({
    required this.badgeLabel,
    required this.title,
    required this.subtitle,
    required this.decorationUrl,
    required this.badgeUrl,
    required this.dateRange,
    required this.tier,
  });

  final String badgeLabel;
  final String title;
  final String subtitle;
  final String? decorationUrl;
  final String? badgeUrl;
  final String dateRange;
  final _RewardTier tier;

  Color get _accentColor => switch (tier) {
    _RewardTier.gold => IceEventPalette.goldLight,
    _RewardTier.silver => IceEventPalette.silverLight,
    _RewardTier.bronze => IceEventPalette.bronzeLight,
    _RewardTier.participant => IceEventPalette.iceCyan,
  };

  Color get _medalColor => switch (tier) {
    _RewardTier.gold => IceEventPalette.gold,
    _RewardTier.silver => IceEventPalette.silver,
    _RewardTier.bronze => IceEventPalette.bronze,
    _RewardTier.participant => IceEventPalette.iceCyan,
  };

  @override
  Widget build(BuildContext context) {
    final isPodium = tier != _RewardTier.participant;
    return IceGlassCard(
      padding: const EdgeInsets.all(12),
      borderRadius: 18,
      highlightBorder: tier == _RewardTier.gold,
      showCornerFrost: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isPodium) ...[
                IceCrownIcon(size: 13, color: _medalColor),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  badgeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _accentColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 38,
                height: 38,
                child: decorationUrl != null
                    ? AnimatedSvgDecoration(url: decorationUrl!, size: 38)
                    : const Icon(
                        CupertinoIcons.sparkles,
                        color: IceEventPalette.iceHighlight,
                        size: 24,
                      ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 28,
                height: 28,
                child: badgeUrl != null
                    ? SvgPicture.network(
                        badgeUrl!,
                        width: 28,
                        height: 28,
                        placeholderBuilder: (_) =>
                            const CupertinoActivityIndicator(radius: 7),
                      )
                    : Icon(
                        CupertinoIcons.rosette,
                        color: _medalColor,
                        size: 22,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              decoration: TextDecoration.none,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Значок «$title»',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: IceEventPalette.iceHighlight.withValues(alpha: 0.78),
              fontSize: 11,
              decoration: TextDecoration.none,
            ),
          ),
          if (dateRange.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Даты проведения:\n$dateRange',
              style: TextStyle(
                color: IceEventPalette.iceCyan.withValues(alpha: 0.8),
                fontSize: 10,
                height: 1.3,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShardBurstPainter extends CustomPainter {
  const _ShardBurstPainter({
    required this.bursts,
    required this.now,
    required this.duration,
  });

  final List<_ShardBurst> bursts;
  final DateTime now;
  final Duration duration;

  @override
  void paint(Canvas canvas, Size size) {
    if (bursts.isEmpty) return;
    final shardPaint = Paint()..style = PaintingStyle.fill;

    for (final burst in bursts) {
      final t = (now.difference(burst.createdAt).inMilliseconds /
              duration.inMilliseconds)
          .clamp(0.0, 1.0);
      if (t >= 1.0) continue;

      final rng = math.Random(burst.seed);
      final count = burst.isCritical ? 18 : 9;
      final alpha = (1.0 - t).clamp(0.0, 1.0);

      // Ударная волна на критическом попадании
      if (burst.isCritical) {
        final wavePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1.0 - t) * 3.5
          ..color = IceEventPalette.iceHighlight.withValues(alpha: alpha * 0.9);
        canvas.drawCircle(burst.origin, 14 + t * 92, wavePaint);
      }

      for (var i = 0; i < count; i++) {
        final angle = rng.nextDouble() * math.pi * 2;
        final speed = (burst.isCritical ? 55 : 32) + rng.nextDouble() * 55;
        final dx = math.cos(angle) * speed * t;
        final dy = math.sin(angle) * speed * t + t * t * 34;
        final s = (burst.isCritical ? 5.5 : 4.0) * (1.0 - t * 0.4);
        shardPaint.color =
            (i.isEven ? IceEventPalette.iceHighlight : IceEventPalette.iceCyan)
                .withValues(alpha: alpha);
        canvas.save();
        canvas.translate(burst.origin.dx + dx, burst.origin.dy + dy);
        canvas.rotate(angle + t * 4);
        final poly = Path()
          ..moveTo(0, -s)
          ..lineTo(s * 0.7, 0)
          ..lineTo(0, s * 0.9)
          ..lineTo(-s * 0.6, 0)
          ..close();
        canvas.drawPath(poly, shardPaint);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ShardBurstPainter oldDelegate) =>
      bursts.isNotEmpty || oldDelegate.bursts.isNotEmpty;
}

class _SnowballPanel extends StatelessWidget {
  const _SnowballPanel({
    required this.me,
    required this.balance,
    required this.nowUtc,
    required this.isEventActive,
    required this.isActivatingShield,
    required this.isActivatingAutoClick,
    required this.onOpenLeaderboard,
    required this.onActivateShield,
    required this.onActivateAutoClick,
  });

  final IceEventMe me;
  final IceCubeBalance balance;
  final DateTime nowUtc;
  final bool isEventActive;
  final bool isActivatingShield;
  final bool isActivatingAutoClick;
  final VoidCallback onOpenLeaderboard;
  final VoidCallback onActivateShield;
  final VoidCallback onActivateAutoClick;

  @override
  Widget build(BuildContext context) {
    final maxSlots = balance.maxSnowballs > 0
        ? balance.maxSnowballs
        : (me.maxSnowballs > 0 ? me.maxSnowballs : 3);
    final filled = me.snowballs.clamp(0, maxSlots);
    final isFull = filled >= maxSlots;
    final perBall = balance.clicksPerSnowball > 0
        ? balance.clicksPerSnowball
        : (me.clicksPerSnowball > 0 ? me.clicksPerSnowball : 25);
    final statusText = isFull
        ? 'Максимум · бросьте в лидерборде!'
        : '${me.snowballProgress} / $perBall до снежка';

    final isFrozen = me.isFrozenAt(nowUtc);
    final hasShield = !isFrozen && me.hasShieldAt(nowUtc);
    final shieldRemSec = hasShield
        ? me.shieldUntil!.difference(nowUtc).inSeconds.clamp(1, 9999)
        : 0;
    final hasAutoClick = me.hasAutoClickAt(nowUtc);
    final autoRemSec = hasAutoClick
        ? me.autoClickUntil!.difference(nowUtc).inSeconds.clamp(1, 99999)
        : 0;
    final autoLabel =
        'Авто ${autoRemSec ~/ 60}:${(autoRemSec % 60).toString().padLeft(2, '0')}';

    final isAutoClickOnCooldown =
        !hasAutoClick && me.isAutoClickOnCooldownAt(nowUtc);
    final autoCooldownRemSec = isAutoClickOnCooldown
        ? me.autoClickCooldownUntil!.difference(nowUtc).inSeconds.clamp(1, 99999)
        : 0;
    final autoCooldownLabel =
        'Авто ${autoCooldownRemSec ~/ 60}:${(autoCooldownRemSec % 60).toString().padLeft(2, '0')}';

    final canActivateShield =
        isEventActive &&
        !isFrozen &&
        me.snowballs >= balance.selfShieldCost &&
        !isActivatingShield;
    final canActivateAuto =
        isEventActive &&
        !hasAutoClick &&
        !isAutoClickOnCooldown &&
        !isActivatingAutoClick;

    return IceGlassCard(
      key: const ValueKey('ice_event_snowball_panel'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: 18,
      showCornerFrost: false,
      highlightBorder: filled > 0 || hasShield || hasAutoClick,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: filled > 0 ? onOpenLeaderboard : null,
            child: Row(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(maxSlots, (index) {
                    final isFilled = index < filled;
                    return Padding(
                      padding: EdgeInsets.only(
                        right: index == maxSlots - 1 ? 0 : 7,
                      ),
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: isFilled
                            ? Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const RadialGradient(
                                    center: Alignment(-0.32, -0.35),
                                    colors: [
                                      Color(0xFFFFFFFF),
                                      IceEventPalette.iceHighlight,
                                      IceEventPalette.iceCyan,
                                    ],
                                    stops: [0.0, 0.55, 1.0],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: IceEventPalette.iceCyan.withValues(
                                        alpha: 0.55,
                                      ),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              )
                            : CustomPaint(
                                painter: _DashedCirclePainter(
                                  color: IceEventPalette.iceHighlight
                                      .withValues(alpha: 0.42),
                                ),
                              ),
                      ),
                    );
                  }),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    statusText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isFull
                          ? IceEventPalette.iceCyan
                          : IceEventPalette.iceHighlight.withValues(alpha: 0.9),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
                if (filled > 0) ...[
                  const SizedBox(width: 6),
                  Icon(
                    CupertinoIcons.chevron_right,
                    size: 14,
                    color: IceEventPalette.iceCyan.withValues(alpha: 0.9),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              if (hasShield)
                Container(
                  key: const ValueKey('ice_event_my_shield_pill'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    color: IceEventPalette.iceCyan.withValues(alpha: 0.22),
                    border: Border.all(
                      color: IceEventPalette.iceHighlight.withValues(
                        alpha: 0.45,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        CupertinoIcons.shield_fill,
                        size: 12,
                        color: IceEventPalette.iceHighlight,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Щит $shieldRemSecс',
                        style: const TextStyle(
                          color: IceEventPalette.iceHighlight,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              if (hasAutoClick)
                Container(
                  key: const ValueKey('ice_event_auto_click_pill'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    color: const Color(0xFF10B981).withValues(alpha: 0.24),
                    border: Border.all(
                      color: const Color(0xFF6EE7B7).withValues(alpha: 0.65),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        CupertinoIcons.bolt_fill,
                        size: 12,
                        color: Color(0xFFA7F3D0),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        autoLabel,
                        style: const TextStyle(
                          color: Color(0xFFD1FAE5),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              GestureDetector(
                key: const ValueKey('ice_event_self_shield_btn'),
                onTap: canActivateShield ? onActivateShield : null,
                child: Opacity(
                  opacity: canActivateShield || isActivatingShield ? 1.0 : 0.42,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(
                        colors: [
                          IceEventPalette.iceCyan.withValues(alpha: 0.36),
                          IceEventPalette.iceDeep.withValues(alpha: 0.56),
                        ],
                      ),
                      border: Border.all(
                        color: IceEventPalette.iceHighlight.withValues(
                          alpha: 0.55,
                        ),
                      ),
                    ),
                    child: isActivatingShield
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CupertinoActivityIndicator(
                              radius: 7,
                              color: Color(0xFFFFFFFF),
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                CupertinoIcons.shield_fill,
                                size: 12,
                                color: Color(0xFFFFFFFF),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Щит +${balance.selfShieldSeconds}с',
                                style: const TextStyle(
                                  color: Color(0xFFFFFFFF),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
              if (!hasAutoClick)
                GestureDetector(
                  key: const ValueKey('ice_event_auto_click_btn'),
                  onTap: canActivateAuto ? onActivateAutoClick : null,
                  child: Opacity(
                    opacity: canActivateAuto || isActivatingAutoClick
                        ? 1.0
                        : 0.42,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF10B981).withValues(alpha: 0.38),
                            const Color(0xFF047857).withValues(alpha: 0.58),
                          ],
                        ),
                        border: Border.all(
                          color: const Color(0xFF6EE7B7).withValues(alpha: 0.6),
                        ),
                      ),
                      child: isActivatingAutoClick
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CupertinoActivityIndicator(
                                radius: 7,
                                color: Color(0xFFFFFFFF),
                              ),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isAutoClickOnCooldown
                                      ? CupertinoIcons.clock
                                      : CupertinoIcons.bolt_fill,
                                  size: 12,
                                  color: const Color(0xFFFFFFFF),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isAutoClickOnCooldown
                                      ? autoCooldownLabel
                                      : 'Авто ${balance.autoClickDurationLabel}',
                                  style: const TextStyle(
                                    color: Color(0xFFFFFFFF),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = color;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: math.min(size.width, size.height) / 2 - 1,
    );
    const dashes = 8;
    const sweep = (math.pi * 2) / dashes * 0.52;
    for (var i = 0; i < dashes; i++) {
      final start = i * (math.pi * 2 / dashes);
      canvas.drawArc(rect, start, sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _FrozenCubeOverlay extends StatelessWidget {
  const _FrozenCubeOverlay({
    required this.frozenBy,
    required this.remainingSeconds,
    this.extended = false,
    this.addedSeconds = 15,
  });

  final String? frozenBy;
  final int remainingSeconds;
  final bool extended;
  final int addedSeconds;

  @override
  Widget build(BuildContext context) {
    final name = frozenBy?.trim();
    final hasName = name != null && name.isNotEmpty;
    final attackerText = extended
        ? (hasName
              ? '$name добавил +$addedSecondsс к вашей заморозке!'
              : 'К вашей заморозке добавлено +$addedSecondsс!')
        : (hasName
              ? '$name попал в вас снежком!'
              : 'В вас попали снежком!');

    return Positioned.fill(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 270),
          child: IceGlassCard(
            key: const ValueKey('ice_event_frozen_overlay'),
            borderRadius: 22,
            blurSigma: 20,
            highlightBorder: true,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  CupertinoIcons.snow,
                  size: 32,
                  color: IceEventPalette.iceHighlight,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Вы заморожены!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  attackerText,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: IceEventPalette.iceHighlight.withValues(alpha: 0.88),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: IceEventPalette.iceCyan.withValues(alpha: 0.24),
                    border: Border.all(
                      color: IceEventPalette.iceHighlight.withValues(
                        alpha: 0.55,
                      ),
                    ),
                  ),
                  child: Text(
                    'Оттаивание через $remainingSecondsс',
                    style: const TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Тёплый янтарный стеклянный оверлей «Передышка!» при срабатывании усталости.
class _FatiguedCubeOverlay extends StatelessWidget {
  const _FatiguedCubeOverlay({
    required this.limitLabel,
    required this.remainingSeconds,
  });

  final String limitLabel;
  final int remainingSeconds;

  @override
  Widget build(BuildContext context) {
    final mins = remainingSeconds ~/ 60;
    final secs = (remainingSeconds % 60).toString().padLeft(2, '0');
    final radius = BorderRadius.circular(22);

    return Positioned.fill(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 276),
          child: ClipRRect(
            key: const ValueKey('ice_event_fatigued_overlay'),
            borderRadius: radius,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFFFEF3C7).withValues(alpha: 0.24),
                      const Color(0xFFF59E0B).withValues(alpha: 0.22),
                      const Color(0xFF78350F).withValues(alpha: 0.62),
                    ],
                  ),
                  border: Border.all(
                    color: const Color(0xFFFCD34D).withValues(alpha: 0.65),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF451A03).withValues(alpha: 0.45),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      CupertinoIcons.timer,
                      size: 30,
                      color: Color(0xFFFDE68A),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Передышка!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFFFFFFFF),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Вы кликали без остановки $limitLabel. Дайте руке отдохнуть.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: const Color(0xFFFEF3C7).withValues(alpha: 0.92),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.28),
                        border: Border.all(
                          color: const Color(0xFFFDE68A).withValues(
                            alpha: 0.65,
                          ),
                        ),
                      ),
                      child: Text(
                        'Отдых: $mins:$secs',
                        style: const TextStyle(
                          color: Color(0xFFFFFFFF),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
