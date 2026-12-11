import 'dart:math' as math;

import 'package:disalive/domain/models/ice_event.dart';
import 'package:disalive/presentation/features/ice_event/widgets/ice_cube_painter.dart';
import 'package:disalive/presentation/features/ice_event/widgets/ice_glass_surface.dart';
import 'package:disalive/presentation/widgets/animated_svg_decoration.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Катсцена разлома (~0.9с тряски → вспышка → осколки + конфетти)
/// и экран победы ивента «Ледяной куб».
class IceEventVictoryView extends StatefulWidget {
  const IceEventVictoryView({
    super.key,
    required this.event,
    required this.playCutscene,
    required this.isEquipping,
    required this.onEquipTap,
    required this.onCutsceneFinished,
  });

  final IceEventInfo event;
  final bool playCutscene;
  final bool isEquipping;
  final VoidCallback onEquipTap;
  final VoidCallback onCutsceneFinished;

  @override
  State<IceEventVictoryView> createState() => _IceEventVictoryViewState();
}

class _IceEventVictoryViewState extends State<IceEventVictoryView>
    with TickerProviderStateMixin {
  late final AnimationController _cutsceneController;
  late final AnimationController _confettiController;
  bool _showingCutscene = false;

  @override
  void initState() {
    super.initState();
    _cutsceneController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    if (widget.playCutscene) {
      _startCutscene();
    }
  }

  @override
  void didUpdateWidget(covariant IceEventVictoryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.playCutscene && widget.playCutscene && !_showingCutscene) {
      _startCutscene();
    }
  }

  void _startCutscene() {
    _showingCutscene = true;
    _cutsceneController.forward(from: 0.0).whenComplete(() {
      if (!mounted) return;
      setState(() => _showingCutscene = false);
      widget.onCutsceneFinished();
    });
  }

  @override
  void dispose() {
    _cutsceneController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showingCutscene) {
      return AnimatedBuilder(
        animation: _cutsceneController,
        builder: (context, _) {
          final t = _cutsceneController.value;
          // 0.0..0.56 (~0.9с): нарастающая тряска куба
          final isShaking = t < 0.56;
          final shakeProgress = (t / 0.56).clamp(0.0, 1.0);
          final amp = 14.0 * shakeProgress;
          final dx = isShaking ? math.sin(t * 95) * amp : 0.0;
          final dy = isShaking ? math.cos(t * 78) * amp * 0.7 : 0.0;

          // 0.56..0.72: вспышка
          final flashAlpha = (t >= 0.52 && t <= 0.76)
              ? math.sin(((t - 0.52) / 0.24) * math.pi).clamp(0.0, 1.0)
              : 0.0;

          // 0.56..1.0: разлёт осколков + конфетти
          final burstT = t > 0.56 ? ((t - 0.56) / 0.44).clamp(0.0, 1.0) : 0.0;

          return Stack(
            alignment: Alignment.center,
            children: [
              if (isShaking)
                Transform.translate(
                  offset: Offset(dx, dy),
                  child: SizedBox(
                    width: 220,
                    height: 220,
                    child: CustomPaint(
                      painter: IceCubePainter(
                        progressPercent: 100,
                        floatPhase: t * math.pi * 6,
                      ),
                    ),
                  ),
                ),
              if (burstT > 0)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ShatterAndConfettiPainter(
                      progress: burstT,
                      isBurst: true,
                    ),
                  ),
                ),
              if (flashAlpha > 0)
                Positioned.fill(
                  child: ColoredBox(
                    color: const Color(
                      0xFFFFFFFF,
                    ).withValues(alpha: flashAlpha * 0.88),
                  ),
                ),
            ],
          );
        },
      );
    }

    final event = widget.event;
    final place = event.currentUserPodiumPlace; // 1, 2, 3 или null
    final decoration = switch (place) {
      1 =>
        event.rewards.uniqueDecoration ?? event.rewards.participantDecoration,
      2 =>
        event.rewards.silverDecoration ?? event.rewards.participantDecoration,
      3 =>
        event.rewards.bronzeDecoration ?? event.rewards.participantDecoration,
      _ => event.rewards.participantDecoration,
    };
    final badge = switch (place) {
      1 => event.rewards.uniqueBadge ?? event.rewards.participantBadge,
      2 => event.rewards.silverBadge ?? event.rewards.participantBadge,
      3 => event.rewards.bronzeBadge ?? event.rewards.participantBadge,
      _ => event.rewards.participantBadge,
    };
    final pillTitle = switch (place) {
      1 => 'Вы заняли 1 место!',
      2 => 'Вы заняли 2 место!',
      3 => 'Вы заняли 3 место!',
      _ => 'Ледяной куб разбит!',
    };
    final headingTitle = switch (place) {
      1 => 'Легендарные награды чемпиона',
      2 => 'Серебряные награды призёра',
      3 => 'Бронзовые награды призёра',
      _ => 'Награды участника события',
    };
    final equipLabel = switch (place) {
      1 => 'Надеть легендарную шапку сейчас',
      2 => 'Надеть серебряную шапку сейчас',
      3 => 'Надеть бронзовую шапку сейчас',
      _ => 'Надеть новогоднюю шапку сейчас',
    };
    final pillAccent = switch (place) {
      1 => IceEventPalette.gold,
      2 => IceEventPalette.silver,
      3 => IceEventPalette.bronze,
      _ => IceEventPalette.iceCyan,
    };
    final pillTextColor = switch (place) {
      1 => IceEventPalette.goldLight,
      2 => IceEventPalette.silverLight,
      3 => IceEventPalette.bronzeLight,
      _ => IceEventPalette.iceHighlight,
    };
    final equipBtnColor = switch (place) {
      1 => const Color(0xFFD97706),
      2 => const Color(0xFF475569),
      3 => const Color(0xFFB45309),
      _ => const Color(0xFF0284C7),
    };
    final canEquip = (event.me?.clicks ?? 0) > 0;
    final podium = event.podium;

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _confettiController,
              builder: (context, _) => CustomPaint(
                painter: _ShatterAndConfettiPainter(
                  progress: _confettiController.value,
                  isBurst: false,
                ),
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            children: [
              IceGlassCard(
                highlightBorder: place != null,
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: pillAccent.withValues(alpha: 0.2),
                        border: Border.all(
                          color: pillAccent.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (place != null) ...[
                            IceCrownIcon(size: 16, color: pillAccent),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            pillTitle,
                            style: TextStyle(
                              color: pillTextColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      headingTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFFFFFFF),
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (decoration != null)
                          Expanded(
                            child: _VictoryRewardTile(
                              title: decoration.name,
                              subtitle: 'Украшение аватара',
                              visual: decoration.imageUrl != null
                                  ? AnimatedSvgDecoration(
                                      url: decoration.imageUrl!,
                                      size: 62,
                                    )
                                  : const Icon(
                                      CupertinoIcons.sparkles,
                                      color: IceEventPalette.iceHighlight,
                                      size: 36,
                                    ),
                            ),
                          ),
                        if (decoration != null && badge != null)
                          const SizedBox(width: 10),
                        if (badge != null)
                          Expanded(
                            child: _VictoryRewardTile(
                              title: badge.name,
                              subtitle: 'Значок профиля',
                              visual: badge.imageUrl != null
                                  ? SvgPicture.network(
                                      badge.imageUrl!,
                                      width: 50,
                                      height: 50,
                                      placeholderBuilder: (_) =>
                                          const CupertinoActivityIndicator(
                                            radius: 10,
                                          ),
                                    )
                                  : Icon(
                                      CupertinoIcons.rosette,
                                      color: pillAccent,
                                      size: 36,
                                    ),
                            ),
                          ),
                      ],
                    ),
                    if (event.lastHitter != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        'Финальный удар нанёс: ${event.lastHitter!.effectiveName}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: IceEventPalette.iceHighlight.withValues(
                            alpha: 0.85,
                          ),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                    if (podium != null && !podium.isEmpty) ...[
                      const SizedBox(height: 12),
                      _PodiumSummary(podium: podium),
                    ] else if (event.winner != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const IceCrownIcon(size: 14),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Лидер #1: ${event.winner!.effectiveName} (${IceEventFormatting.formatNumber(event.winner!.clicks)})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: IceEventPalette.goldLight,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (canEquip) ...[
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoButton(
                          key: const ValueKey('ice_event_equip_btn'),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          borderRadius: BorderRadius.circular(16),
                          color: equipBtnColor,
                          onPressed: widget.isEquipping
                              ? null
                              : widget.onEquipTap,
                          child: widget.isEquipping
                              ? const CupertinoActivityIndicator(
                                  color: Color(0xFFFFFFFF),
                                )
                              : Text(
                                  equipLabel,
                                  style: const TextStyle(
                                    color: Color(0xFFFFFFFF),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PodiumSummary extends StatelessWidget {
  const _PodiumSummary({required this.podium});

  final IceEventPodium podium;

  @override
  Widget build(BuildContext context) {
    final rows = <(int, IceEventUser, Color, Color)>[
      if (podium.first != null)
        (1, podium.first!, IceEventPalette.gold, IceEventPalette.goldLight),
      if (podium.second != null)
        (2, podium.second!, IceEventPalette.silver, IceEventPalette.silverLight),
      if (podium.third != null)
        (3, podium.third!, IceEventPalette.bronze, IceEventPalette.bronzeLight),
    ];

    return Column(
      children: [
        for (final (rank, user, medalColor, textColor) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IceCrownIcon(size: 13, color: medalColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '#$rank ${user.effectiveName} (${IceEventFormatting.formatNumber(user.clicks)})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _VictoryRewardTile extends StatelessWidget {
  const _VictoryRewardTile({
    required this.title,
    required this.subtitle,
    required this.visual,
  });

  final String title;
  final String subtitle;
  final Widget visual;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: IceEventPalette.iceHighlight.withValues(alpha: 0.08),
        border: Border.all(
          color: IceEventPalette.iceHighlight.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        children: [
          SizedBox(height: 64, child: Center(child: visual)),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 13,
              fontWeight: FontWeight.w700,
              decoration: TextDecoration.none,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: IceEventPalette.iceCyan.withValues(alpha: 0.85),
              fontSize: 11,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShatterAndConfettiPainter extends CustomPainter {
  const _ShatterAndConfettiPainter({
    required this.progress,
    required this.isBurst,
  });

  final double progress;
  final bool isBurst;

  static const _colors = [
    IceEventPalette.iceHighlight,
    IceEventPalette.iceCyan,
    IceEventPalette.gold,
    Color(0xFF38BDF8),
    Color(0xFFF43F5E),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(2026);
    final paint = Paint()..style = PaintingStyle.fill;
    final center = Offset(size.width * 0.5, size.height * 0.42);

    if (isBurst) {
      // Осколки льда + взрыв конфетти из центра
      for (var i = 0; i < 40; i++) {
        final angle = rng.nextDouble() * math.pi * 2;
        final speed = 70 + rng.nextDouble() * 190;
        final x = center.dx + math.cos(angle) * speed * progress;
        final y =
            center.dy +
            math.sin(angle) * speed * progress +
            progress * progress * 90;
        final alpha = (1.0 - progress).clamp(0.0, 1.0);
        paint.color = _colors[i % _colors.length].withValues(alpha: alpha);
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(progress * (3 + i % 5));
        final s = 4.0 + (i % 5) * 2.0;
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: s, height: s * 0.65), paint);
        canvas.restore();
      }
      return;
    }

    // Мягкое праздничное конфетти на экране победы
    for (var i = 0; i < 26; i++) {
      final t = (progress + i / 26.0) % 1.0;
      final x =
          size.width * rng.nextDouble() + math.sin(t * math.pi * 4 + i) * 14;
      final y = size.height * t;
      final alpha = math.sin(t * math.pi).clamp(0.0, 1.0) * 0.55;
      paint.color = _colors[i % _colors.length].withValues(alpha: alpha);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * math.pi * 4 + i);
      canvas.drawRect(
        const Rect.fromLTWH(-3, -2, 6, 4),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ShatterAndConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isBurst != isBurst;
}
