import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/cupertino.dart';

/// Палитра Liquid Glassmorphism для ивента «Ледяной куб».
class IceEventPalette {
  static const Color iceHighlight = Color(0xFFE0F2FE);
  static const Color iceCyan = Color(0xFF7DD3FC);
  static const Color iceDeep = Color(0xFF0E7490);
  static const Color bgTop = Color(0xFF06131F);
  static const Color bgMid = Color(0xFF0A2236);
  static const Color bgBottom = Color(0xFF071625);
  static const Color gold = Color(0xFFFBBF24);
  static const Color goldLight = Color(0xFFFDE68A);
  static const Color silver = Color(0xFFCBD5E1);
  static const Color silverLight = Color(0xFFF1F5F9);
  static const Color bronze = Color(0xFFD97706);
  static const Color bronzeLight = Color(0xFFFDBA74);
}

/// Форматирование чисел, таймера, дат и стадий разрушения куба.
class IceEventFormatting {
  static String formatNumber(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final fromEnd = s.length - i;
      if (i > 0 && fromEnd % 3 == 0) buf.write(' ');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  static String formatCountdown(DateTime? endsAt, DateTime nowUtc) {
    if (endsAt == null) return '—';
    final diff = endsAt.difference(nowUtc);
    if (diff.isNegative || diff.inSeconds <= 0) return 'Завершён';
    final days = diff.inDays;
    final hours = diff.inHours % 24;
    final mins = diff.inMinutes % 60;
    final secs = diff.inSeconds % 60;
    if (days > 0) {
      return '$daysд ${hours.toString().padLeft(2, '0')}ч ${mins.toString().padLeft(2, '0')}м';
    }
    return '${hours.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  static String formatDateRange(DateTime? start, DateTime? end) {
    if (start == null && end == null) return '';
    const months = [
      'янв',
      'фев',
      'мар',
      'апр',
      'мая',
      'июн',
      'июл',
      'авг',
      'сен',
      'окт',
      'ноя',
      'дек',
    ];
    String fmt(DateTime dt) {
      final local = dt.toLocal();
      return '${local.day} ${months[local.month - 1]}';
    }

    if (start != null && end != null) {
      return '${fmt(start)} – ${fmt(end)}';
    }
    if (start != null) return 'с ${fmt(start)}';
    return 'до ${fmt(end!)}';
  }

  static String stageTitle(double progressPercent, bool isCompleted) {
    if (isCompleted || progressPercent >= 100) return 'Лёд разбит!';
    if (progressPercent >= 95) return 'Финальный удар!';
    if (progressPercent >= 75) return 'Почти пробили!';
    if (progressPercent >= 50) return 'Лёд трещит!';
    if (progressPercent >= 25) return 'Первые трещины';
    return 'Вечная мерзлота';
  }
}

/// Контейнер в стиле Apple iOS / visionOS Liquid Glassmorphism
/// с морозным инеем в правом верхнем и левом нижнем углах.
class IceGlassCard extends StatelessWidget {
  const IceGlassCard({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.padding = const EdgeInsets.all(14),
    this.blurSigma = 18,
    this.showCornerFrost = true,
    this.highlightBorder = false,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final double blurSigma;
  final bool showCornerFrost;
  final bool highlightBorder;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Stack(
          children: [
            Container(
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    IceEventPalette.iceHighlight.withValues(alpha: 0.16),
                    IceEventPalette.iceCyan.withValues(alpha: 0.10),
                    IceEventPalette.iceDeep.withValues(alpha: 0.18),
                  ],
                ),
                border: Border.all(
                  color: highlightBorder
                      ? IceEventPalette.iceCyan.withValues(alpha: 0.65)
                      : IceEventPalette.iceHighlight.withValues(alpha: 0.28),
                  width: highlightBorder ? 1.3 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF001422).withValues(alpha: 0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: child,
            ),
            // Светлая спекулярная грань сверху
            Positioned(
              top: 0,
              left: borderRadius * 0.6,
              right: borderRadius * 0.6,
              height: 1.5,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        IceEventPalette.iceHighlight.withValues(alpha: 0.0),
                        IceEventPalette.iceHighlight.withValues(alpha: 0.65),
                        IceEventPalette.iceHighlight.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (showCornerFrost)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _IceCornerFrostPainter()),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Морозный эффект инея (штрихи + кристаллы льда) в правом верхнем и левом нижнем углах.
class _IceCornerFrostPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 24 || size.height < 20) return;
    final w = size.width;
    final h = size.height;

    void drawMist(Offset center, double radius, double alpha) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            IceEventPalette.iceHighlight.withValues(alpha: alpha),
            IceEventPalette.iceCyan.withValues(alpha: alpha * 0.35),
            IceEventPalette.iceCyan.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    final mistR = math.min(math.max(w * 0.24, 38.0), 86.0);
    // Правый верхний угол
    drawMist(Offset(w, 0), mistR, 0.24);
    // Левый нижний угол
    drawMist(Offset(0, h), mistR * 0.9, 0.22);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.85;
    final rng = math.Random(1231);

    // Штрихи инея в правом верхнем углу
    for (var i = 0; i < 9; i++) {
      final sx = w - rng.nextDouble() * math.min(w * 0.22, 46);
      final sy = rng.nextDouble() * math.min(h * 0.45, 34);
      final angle = math.pi * (0.6 + rng.nextDouble() * 0.45);
      final len = 5.0 + rng.nextDouble() * 11.0;
      stroke.color = IceEventPalette.iceHighlight.withValues(
        alpha: 0.14 + rng.nextDouble() * 0.22,
      );
      canvas.drawLine(
        Offset(sx, sy),
        Offset(sx + math.cos(angle) * len, sy + math.sin(angle) * len),
        stroke,
      );
    }

    // Штрихи инея в левом нижнем углу
    for (var i = 0; i < 8; i++) {
      final sx = rng.nextDouble() * math.min(w * 0.22, 44);
      final sy = h - rng.nextDouble() * math.min(h * 0.45, 32);
      final angle = -math.pi * (0.08 + rng.nextDouble() * 0.42);
      final len = 5.0 + rng.nextDouble() * 11.0;
      stroke.color = IceEventPalette.iceHighlight.withValues(
        alpha: 0.14 + rng.nextDouble() * 0.20,
      );
      canvas.drawLine(
        Offset(sx, sy),
        Offset(sx + math.cos(angle) * len, sy + math.sin(angle) * len),
        stroke,
      );
    }

    // Два маленьких шестилучевых кристалла льда
    _drawCrystal(canvas, Offset(w - 14, 13), 5.0, 0.42);
    _drawCrystal(canvas, Offset(14, h - 13), 4.5, 0.36);
  }

  void _drawCrystal(Canvas canvas, Offset center, double r, double alpha) {
    final p = Paint()
      ..color = IceEventPalette.iceHighlight.withValues(alpha: alpha)
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      canvas.drawLine(
        center,
        Offset(center.dx + math.cos(a) * r, center.dy + math.sin(a) * r),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _IceCornerFrostPainter oldDelegate) => false;
}

/// Векторная золотая корона для #1 (без Unicode-эмодзи).
class IceCrownIcon extends StatelessWidget {
  const IceCrownIcon({
    super.key,
    this.size = 18,
    this.color = IceEventPalette.gold,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CrownPainter(color: color)),
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.12, h * 0.78)
      ..lineTo(w * 0.08, h * 0.30)
      ..lineTo(w * 0.32, h * 0.52)
      ..lineTo(w * 0.50, h * 0.18)
      ..lineTo(w * 0.68, h * 0.52)
      ..lineTo(w * 0.92, h * 0.30)
      ..lineTo(w * 0.88, h * 0.78)
      ..close();

    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [IceEventPalette.goldLight, color],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, fill);

    final baseRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.12, h * 0.80, w * 0.76, h * 0.11),
      Radius.circular(h * 0.05),
    );
    canvas.drawRRect(baseRect, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _CrownPainter oldDelegate) =>
      oldDelegate.color != color;
}
