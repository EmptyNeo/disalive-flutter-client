import 'dart:math' as math;

import 'package:disalive/presentation/features/ice_event/widgets/ice_glass_surface.dart';
import 'package:flutter/cupertino.dart';

/// Многослойный ледяной куб с изометрическими гранями, просвечивающим
/// силуэтом новогодней шапки, прогрессивными трещинами, кольцом кулдауна
/// и опциональной вспыхивающей «кристальной трещиной».
class IceCubePainter extends CustomPainter {
  const IceCubePainter({
    required this.progressPercent,
    this.floatPhase = 0.0,
    this.cooldownFraction = 0.0,
    this.weakSpotNormalized,
    this.weakSpotPulse = 0.0,
    this.showCooldownRing = false,
  });

  /// Прогресс разрушения 0..100.
  final double progressPercent;

  /// Фаза парения (0..2π).
  final double floatPhase;

  /// Остаток кулдауна 0..1 (1 = только что кликнули, 0 = готов).
  final double cooldownFraction;

  /// Позиция слабой «кристальной трещины» в координатах 0..1 внутри куба.
  final Offset? weakSpotNormalized;
  final double weakSpotPulse;
  final bool showCooldownRing;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.5 + math.sin(floatPhase) * (h * 0.025);
    final r = math.min(w, h) * 0.34;

    // 1. Внешняя ледяная аура
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          IceEventPalette.iceCyan.withValues(alpha: 0.32),
          IceEventPalette.iceDeep.withValues(alpha: 0.12),
          IceEventPalette.iceDeep.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r * 1.45));
    canvas.drawCircle(Offset(cx, cy), r * 1.45, auraPaint);

    // 2. Кольцо кулдауна вокруг куба (если активно)
    if (showCooldownRing && cooldownFraction > 0.01) {
      final ringRect = Rect.fromCircle(center: Offset(cx, cy), radius: r * 1.28);
      final bgRing = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = IceEventPalette.iceHighlight.withValues(alpha: 0.14);
      canvas.drawArc(ringRect, 0, math.pi * 2, false, bgRing);

      final fgRing = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.2
        ..color = IceEventPalette.iceCyan.withValues(alpha: 0.85);
      canvas.drawArc(
        ringRect,
        -math.pi / 2,
        math.pi * 2 * cooldownFraction.clamp(0.0, 1.0),
        false,
        fgRing,
      );
    }

    // Вершины правильного изометрического куба (все рёбра равны r)
    final dx = r * 0.866;
    final dy = r * 0.50;
    final top = Offset(cx, cy - r);
    final upperLeft = Offset(cx - dx, cy - dy);
    final upperRight = Offset(cx + dx, cy - dy);
    final center = Offset(cx, cy);
    final lowerLeft = Offset(cx - dx, cy + dy);
    final lowerRight = Offset(cx + dx, cy + dy);
    final bottom = Offset(cx, cy + r);

    // 3. Силуэт новогодней шапки внутри куба (просвечивает сквозь лёд)
    _drawSantaHatSilhouette(
      canvas,
      Offset(cx, cy + r * 0.05),
      r * 0.72,
      (0.32 + (progressPercent / 100.0) * 0.48).clamp(0.32, 0.85),
    );

    // 4. Три полупрозрачные ледяные грани
    final topFace = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(upperRight.dx, upperRight.dy)
      ..lineTo(center.dx, center.dy)
      ..lineTo(upperLeft.dx, upperLeft.dy)
      ..close();

    final leftFace = Path()
      ..moveTo(upperLeft.dx, upperLeft.dy)
      ..lineTo(center.dx, center.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(lowerLeft.dx, lowerLeft.dy)
      ..close();

    final rightFace = Path()
      ..moveTo(upperRight.dx, upperRight.dy)
      ..lineTo(lowerRight.dx, lowerRight.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(center.dx, center.dy)
      ..close();

    canvas.drawPath(
      topFace,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            IceEventPalette.iceHighlight.withValues(alpha: 0.72),
            IceEventPalette.iceCyan.withValues(alpha: 0.46),
          ],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
    );

    canvas.drawPath(
      leftFace,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            IceEventPalette.iceCyan.withValues(alpha: 0.48),
            IceEventPalette.iceDeep.withValues(alpha: 0.54),
          ],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
    );

    canvas.drawPath(
      rightFace,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            IceEventPalette.iceHighlight.withValues(alpha: 0.36),
            IceEventPalette.iceDeep.withValues(alpha: 0.66),
          ],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
    );

    // 5. Прогрессивные трещины по проценту разрушения
    _drawCracks(canvas, Offset(cx, cy), r, progressPercent);

    // 6. Спекулярные рёбра и ледяной блик
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.1, r * 0.028)
      ..strokeJoin = StrokeJoin.round
      ..color = IceEventPalette.iceHighlight.withValues(alpha: 0.78);

    canvas.drawPath(topFace, edgePaint);
    canvas.drawPath(leftFace, edgePaint..color = IceEventPalette.iceHighlight.withValues(alpha: 0.48));
    canvas.drawPath(rightFace, edgePaint..color = IceEventPalette.iceCyan.withValues(alpha: 0.45));

    // Внутренний косой блик на левой грани
    final glare = Path()
      ..moveTo(upperLeft.dx + r * 0.14, upperLeft.dy + r * 0.18)
      ..lineTo(upperLeft.dx + r * 0.40, upperLeft.dy + r * 0.30)
      ..lineTo(upperLeft.dx + r * 0.24, lowerLeft.dy - r * 0.14)
      ..lineTo(upperLeft.dx + r * 0.08, lowerLeft.dy - r * 0.24)
      ..close();
    canvas.drawPath(
      glare,
      Paint()..color = IceEventPalette.iceHighlight.withValues(alpha: 0.24),
    );

    // 7. Вспыхивающая «кристальная трещина» (слабая точка)
    if (weakSpotNormalized != null) {
      final spot = Offset(
        cx + (weakSpotNormalized!.dx - 0.5) * r * 1.15,
        cy + (weakSpotNormalized!.dy - 0.5) * r * 1.05,
      );
      final pulseR = r * (0.20 + 0.12 * math.sin(weakSpotPulse * math.pi * 2));
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFFFFF).withValues(alpha: 0.95),
            IceEventPalette.iceCyan.withValues(alpha: 0.75),
            IceEventPalette.iceCyan.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: spot, radius: pulseR * 1.6));
      canvas.drawCircle(spot, pulseR * 1.6, glowPaint);

      final starPaint = Paint()
        ..color = const Color(0xFFFFFFFF)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3 + weakSpotPulse * 0.7;
        final len = i.isEven ? pulseR * 0.85 : pulseR * 0.5;
        canvas.drawLine(
          spot,
          Offset(spot.dx + math.cos(a) * len, spot.dy + math.sin(a) * len),
          starPaint,
        );
      }
    }
  }

  void _drawSantaHatSilhouette(
    Canvas canvas,
    Offset center,
    double scale,
    double opacity,
  ) {
    final hatRed = Paint()
      ..color = const Color(0xFFE11D48).withValues(alpha: opacity);
    final hatWhite = Paint()
      ..color = const Color(0xFFF8FAFC).withValues(alpha: opacity * 0.95);

    // Красный колпак
    final body = Path()
      ..moveTo(center.dx - scale * 0.52, center.dy + scale * 0.24)
      ..quadraticBezierTo(
        center.dx - scale * 0.10,
        center.dy - scale * 0.72,
        center.dx + scale * 0.44,
        center.dy - scale * 0.34,
      )
      ..quadraticBezierTo(
        center.dx + scale * 0.58,
        center.dy - scale * 0.14,
        center.dx + scale * 0.50,
        center.dy + scale * 0.06,
      )
      ..quadraticBezierTo(
        center.dx + scale * 0.32,
        center.dy - scale * 0.08,
        center.dx + scale * 0.44,
        center.dy + scale * 0.24,
      )
      ..close();
    canvas.drawPath(body, hatRed);

    // Белая меховая опушка
    final brim = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx - scale * 0.04, center.dy + scale * 0.28),
        width: scale * 1.12,
        height: scale * 0.26,
      ),
      Radius.circular(scale * 0.13),
    );
    canvas.drawRRect(brim, hatWhite);

    // Помпон
    canvas.drawCircle(
      Offset(center.dx + scale * 0.52, center.dy - scale * 0.02),
      scale * 0.16,
      hatWhite,
    );
  }

  void _drawCracks(Canvas canvas, Offset c, double r, double pct) {
    if (pct < 8) return;
    final crackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = math.max(1.0, r * 0.024)
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.78);

    void drawBranch(List<Offset> pts) {
      final p = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < pts.length; i++) {
        p.lineTo(pts[i].dx, pts[i].dy);
      }
      canvas.drawPath(p, crackPaint);
    }

    // Стадия 1 (от 8% / 25%): первые трещины на верхней и правой грани
    drawBranch([
      Offset(c.dx + r * 0.06, c.dy - r * 0.12),
      Offset(c.dx + r * 0.26, c.dy - r * 0.36),
      Offset(c.dx + r * 0.48, c.dy - r * 0.30),
    ]);

    if (pct >= 25) {
      drawBranch([
        Offset(c.dx - r * 0.05, c.dy + r * 0.06),
        Offset(c.dx - r * 0.34, c.dy + r * 0.24),
        Offset(c.dx - r * 0.56, c.dy + r * 0.18),
      ]);
      drawBranch([
        Offset(c.dx + r * 0.26, c.dy - r * 0.36),
        Offset(c.dx + r * 0.20, c.dy - r * 0.62),
      ]);
    }

    if (pct >= 50) {
      drawBranch([
        Offset(c.dx + r * 0.04, c.dy + r * 0.12),
        Offset(c.dx + r * 0.36, c.dy + r * 0.44),
        Offset(c.dx + r * 0.62, c.dy + r * 0.34),
      ]);
      drawBranch([
        Offset(c.dx - r * 0.34, c.dy + r * 0.24),
        Offset(c.dx - r * 0.28, c.dy + r * 0.58),
      ]);
    }

    if (pct >= 75) {
      drawBranch([
        Offset(c.dx - r * 0.12, c.dy - r * 0.26),
        Offset(c.dx - r * 0.44, c.dy - r * 0.44),
        Offset(c.dx - r * 0.68, c.dy - r * 0.26),
      ]);
      drawBranch([
        Offset(c.dx + r * 0.36, c.dy + r * 0.44),
        Offset(c.dx + r * 0.18, c.dy + r * 0.78),
      ]);
    }

    if (pct >= 95) {
      // Финальное свечение из разломов
      final glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, r * 0.05)
        ..color = IceEventPalette.iceCyan.withValues(alpha: 0.65)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas.drawLine(
        Offset(c.dx - r * 0.5, c.dy - r * 0.3),
        Offset(c.dx + r * 0.5, c.dy + r * 0.45),
        glow,
      );
      canvas.drawLine(
        Offset(c.dx + r * 0.4, c.dy - r * 0.4),
        Offset(c.dx - r * 0.35, c.dy + r * 0.6),
        glow,
      );
    }
  }

  @override
  bool shouldRepaint(covariant IceCubePainter oldDelegate) =>
      oldDelegate.progressPercent != progressPercent ||
      oldDelegate.floatPhase != floatPhase ||
      oldDelegate.cooldownFraction != cooldownFraction ||
      oldDelegate.weakSpotNormalized != weakSpotNormalized ||
      oldDelegate.weakSpotPulse != weakSpotPulse ||
      oldDelegate.showCooldownRing != showCooldownRing;
}
