import 'dart:math' as math;

import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/presentation/bloc/theme/theme_cubit.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Adds a winter snowdrift cap along the top edge and/or icy frosted crystals
/// in the corners of a rounded UI surface (e.g. chat input, header, cards).
class WinterFrostDecorator extends StatelessWidget {
  const WinterFrostDecorator({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.showSnowCap = true,
    this.showFrost = true,
    this.snowCapHeight = 8.0,
    this.snowCapInset = 10.0,
    this.frostIntensity = 1.0,
    this.enabledOverride,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final bool showSnowCap;
  final bool showFrost;
  final double snowCapHeight;
  final double snowCapInset;
  final double frostIntensity;
  final bool? enabledOverride;

  static bool isWinterEnabled(BuildContext context) {
    try {
      return context.select<ThemeCubit, bool>(
        (cubit) => cubit.state.winterEffectsEnabled,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = enabledOverride ?? isWinterEnabled(context);
    if (!enabled || (!showSnowCap && !showFrost)) {
      return child;
    }

    final isDark = AppColors.isDarkMode();

    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (showFrost)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: ClipRRect(
                  borderRadius: borderRadius,
                  child: CustomPaint(
                    key: const ValueKey('winter_frost_overlay'),
                    painter: _CornerFrostPainter(
                      isDark: isDark,
                      intensity: frostIntensity,
                      borderRadius: borderRadius,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (showSnowCap)
          Positioned(
            top: -snowCapHeight,
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  key: const ValueKey('winter_snow_cap'),
                  painter: _SnowCapPainter(
                    isDark: isDark,
                    snowCapHeight: snowCapHeight,
                    snowCapInset: snowCapInset,
                    borderRadius: borderRadius,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SnowCapPainter extends CustomPainter {
  const _SnowCapPainter({
    required this.isDark,
    required this.snowCapHeight,
    required this.snowCapInset,
    required this.borderRadius,
  });

  final bool isDark;
  final double snowCapHeight;
  final double snowCapInset;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final elementH = size.height - snowCapHeight;
    if (w <= 8 || snowCapHeight <= 1.5 || elementH <= 2) return;

    final maxR = math.min(w, elementH) * 0.5;
    final rxL = borderRadius.topLeft.x.clamp(0.0, maxR);
    final ryL = borderRadius.topLeft.y.clamp(0.0, maxR);
    final rxR = borderRadius.topRight.x.clamp(0.0, maxR);
    final ryR = borderRadius.topRight.y.clamp(0.0, maxR);

    // Ограничиваем боковой отступ, чтобы снег не выходил на почти вертикальные стенки
    final minInsetL = rxL > 0 ? rxL * 0.22 : 0.0;
    final minInsetR = rxR > 0 ? rxR * 0.22 : 0.0;
    final startX = math.max(snowCapInset, minInsetL).clamp(0.0, w * 0.35);
    final endX = (w - math.max(snowCapInset, minInsetR)).clamp(w * 0.65, w);
    final spanW = endX - startX;
    if (spanW <= 6) return;

    // Точная Y-координата верхнего контура скруглённого элемента
    double baseY(double x) {
      if (rxL > 0 && x < rxL) {
        final ratio = ((rxL - x) / rxL).clamp(0.0, 1.0);
        return snowCapHeight +
            ryL * (1.0 - math.sqrt(math.max(0.0, 1.0 - ratio * ratio)));
      }
      if (rxR > 0 && x > w - rxR) {
        final ratio = ((x - (w - rxR)) / rxR).clamp(0.0, 1.0);
        return snowCapHeight +
            ryR * (1.0 - math.sqrt(math.max(0.0, 1.0 - ratio * ratio)));
      }
      return snowCapHeight;
    }

    final topPoints = <Offset>[];
    final bottomPoints = <Offset>[];
    const segments = 32;
    var maxBottomY = snowCapHeight;

    for (var i = 0; i <= segments; i++) {
      final frac = i / segments;
      final x = startX + frac * spanW;
      final surfaceY = baseY(x);
      final edgeTaper = math.sin(frac * math.pi).clamp(0.0, 1.0);
      // Плавно сводим толщину сугроба в 0 по краям, чтобы он мягко ложился на дугу
      final taper = math.pow(edgeTaper, 0.42).toDouble();
      final wave =
          0.62 +
          0.22 * math.sin(frac * math.pi * 5.2 + 0.4) +
          0.14 * math.cos(frac * math.pi * 11.4 + 1.1);
      final thickness = snowCapHeight * 0.92 * wave * taper;
      final topY = surfaceY - thickness;
      // Небольшой нахлёст (+1.2px) внутрь верхней кромки элемента убирает зазор
      final bottomY = surfaceY + 1.2 * taper;
      if (bottomY > maxBottomY) maxBottomY = bottomY;
      topPoints.add(Offset(x, topY));
      bottomPoints.add(Offset(x, bottomY));
    }

    final path = Path()..moveTo(bottomPoints.first.dx, bottomPoints.first.dy);
    // Верхняя волнистая кромка сугроба слева направо
    for (var i = 1; i < topPoints.length; i++) {
      final prev = topPoints[i - 1];
      final curr = topPoints[i];
      final midX = (prev.dx + curr.dx) / 2;
      final midY = (prev.dy + curr.dy) / 2;
      path.quadraticBezierTo(prev.dx, prev.dy, midX, midY);
    }
    path.lineTo(topPoints.last.dx, topPoints.last.dy);
    // Нижняя кромка сугроба справа налево строго по контуру элемента
    for (var i = bottomPoints.length - 1; i >= 0; i--) {
      path.lineTo(bottomPoints[i].dx, bottomPoints[i].dy);
    }
    path.close();

    // Subtle icy shadow under the snow ridge
    final shadowPaint = Paint()
      ..color = const Color(0xFF8CC5FF).withValues(alpha: isDark ? 0.16 : 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    canvas.drawPath(path.shift(const Offset(0, 1)), shadowPaint);

    // Snow fill gradient (crisp white on top -> icy pale blue at base)
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? const [Color(0xFFF6FBFF), Color(0xFFDCEEFF), Color(0xFFC8E2FA)]
            : const [Color(0xFFFFFFFF), Color(0xFFE6F3FF), Color(0xFFCDE5FF)],
      ).createShader(Rect.fromLTWH(0, 0, w, maxBottomY + 1));
    canvas.drawPath(path, fillPaint);

    if (!isDark) {
      final outline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = const Color(0xFF9BC8EE).withValues(alpha: 0.6);
      canvas.drawPath(path, outline);
    }
  }

  @override
  bool shouldRepaint(covariant _SnowCapPainter oldDelegate) =>
      oldDelegate.isDark != isDark ||
      oldDelegate.snowCapHeight != snowCapHeight ||
      oldDelegate.snowCapInset != snowCapInset ||
      oldDelegate.borderRadius != borderRadius;
}

class _CornerFrostPainter extends CustomPainter {
  const _CornerFrostPainter({
    required this.isDark,
    required this.intensity,
    required this.borderRadius,
  });

  final bool isDark;
  final double intensity;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final w = size.width;
    final h = size.height;
    final frostColor = isDark
        ? const Color(0xFFDDF1FF)
        : const Color(0xFF7CB8EB);
    final isCompact = w < 150 || h < 42;
    final alphaScale = (isDark ? 1.0 : 0.9) * intensity * (isCompact ? 1.35 : 1.0);

    // Смещаем центры дымки к фактической дуге скруглённых углов,
    // чтобы на круглых и компактных кнопках иней не обрезался ClipRRect'ом.
    final maxR = math.min(w, h) * 0.5;
    double cornerInset(Radius r) => r.x.clamp(0.0, maxR) * 0.293;
    final blInset = cornerInset(borderRadius.bottomLeft);
    final brInset = cornerInset(borderRadius.bottomRight);
    final trInset = cornerInset(borderRadius.topRight);
    final tlInset = cornerInset(borderRadius.topLeft);

    // 1. Soft frosty mist in corners (like Antigravity input)
    final cornerRadius = isCompact
        ? math.max(w * 0.52, h * 0.62)
        : math.min(w * 0.28, math.max(h * 1.4, 72.0));
    void drawMist(Offset center, double radius, double alpha) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            frostColor.withValues(alpha: (alpha * alphaScale).clamp(0.0, 0.75)),
            frostColor.withValues(
              alpha: (alpha * 0.38 * alphaScale).clamp(0.0, 0.5),
            ),
            frostColor.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    drawMist(Offset(blInset, h - blInset), cornerRadius * 0.85, 0.24);
    drawMist(Offset(w - brInset, h - brInset), cornerRadius, 0.28);
    drawMist(Offset(w - trInset, trInset), cornerRadius * 0.75, 0.18);
    if (isCompact) {
      drawMist(Offset(tlInset, tlInset), cornerRadius * 0.65, 0.16);
    }

    // 2. Delicate crystalline frost needles & speckles in corners
    final crystalPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = isCompact ? 0.7 : 0.8;
    final dotPaint = Paint()..style = PaintingStyle.fill;

    final rng = math.Random(7331);
    final needleScale = isCompact ? 0.35 : 1.0;
    final needleAlphaFactor = isCompact ? 0.55 : 1.0;

    // Bottom-left frost crystals
    final blCount = isCompact ? 4 : 10;
    for (var i = 0; i < blCount; i++) {
      final startX = blInset + rng.nextDouble() * math.min(w * 0.16, 42);
      final startY =
          h - blInset * 0.6 - rng.nextDouble() * math.min(h * 0.45, 28);
      final angle = -math.pi * (0.1 + rng.nextDouble() * 0.45);
      final len = (6.0 + rng.nextDouble() * 14.0) * needleScale;
      crystalPaint.color = frostColor.withValues(
        alpha:
            ((0.12 + rng.nextDouble() * 0.20) * alphaScale * needleAlphaFactor)
                .clamp(0.0, 0.7),
      );
      canvas.drawLine(
        Offset(startX, startY),
        Offset(startX + math.cos(angle) * len, startY + math.sin(angle) * len),
        crystalPaint,
      );
    }

    // Right side frost crystals
    final rCount = isCompact ? 5 : 14;
    for (var i = 0; i < rCount; i++) {
      final startX = w - brInset - rng.nextDouble() * math.min(w * 0.18, 58);
      final startY =
          trInset * 0.5 + rng.nextDouble() * math.max(1.0, h - trInset);
      final angle = math.pi * (0.55 + rng.nextDouble() * 0.9);
      final len = (6.0 + rng.nextDouble() * 16.0) * needleScale;
      crystalPaint.color = frostColor.withValues(
        alpha:
            ((0.12 + rng.nextDouble() * 0.22) * alphaScale * needleAlphaFactor)
                .clamp(0.0, 0.7),
      );
      canvas.drawLine(
        Offset(startX, startY),
        Offset(startX + math.cos(angle) * len, startY + math.sin(angle) * len),
        crystalPaint,
      );
    }

    // Fine frost dust speckles on both edges
    final dotCount = isCompact ? 16 : 28;
    for (var i = 0; i < dotCount; i++) {
      final onRight = i >= (dotCount ~/ 3);
      final x = onRight
          ? w - brInset * 0.6 - rng.nextDouble() * math.min(w * 0.28, 68)
          : blInset * 0.6 + rng.nextDouble() * math.min(w * 0.22, 48);
      final y = rng.nextDouble() * h;
      final r = (0.55 + rng.nextDouble() * 0.9) * (isCompact ? 0.9 : 1.0);
      dotPaint.color = frostColor.withValues(
        alpha: ((0.14 + rng.nextDouble() * 0.28) * alphaScale).clamp(0.0, 0.75),
      );
      canvas.drawCircle(Offset(x, y), r, dotPaint);
    }

    // 3. Crisp icy top rim highlight
    final rrect = borderRadius.toRRect(Offset.zero & size);
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = isCompact ? 1.2 : 1.0
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          frostColor.withValues(alpha: (0.42 * alphaScale).clamp(0.0, 0.85)),
          frostColor.withValues(alpha: (0.12 * alphaScale).clamp(0.0, 0.4)),
          frostColor.withValues(alpha: (0.24 * alphaScale).clamp(0.0, 0.6)),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(rrect.deflate(0.5), rimPaint);
  }

  @override
  bool shouldRepaint(covariant _CornerFrostPainter oldDelegate) =>
      oldDelegate.isDark != isDark ||
      oldDelegate.intensity != intensity ||
      oldDelegate.borderRadius != borderRadius;
}
