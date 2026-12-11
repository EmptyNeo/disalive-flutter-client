import 'dart:math' as math;
import 'dart:ui';

import 'package:disalive/domain/models/ice_event.dart';
import 'package:disalive/presentation/features/ice_event/widgets/ice_cube_painter.dart';
import 'package:disalive/presentation/features/ice_event/widgets/ice_glass_surface.dart';
import 'package:flutter/cupertino.dart';

/// Плавающий стеклянный squircle-виджет «Ледяной куб» на HomeScreen.
class IceEventFloatingWidget extends StatefulWidget {
  const IceEventFloatingWidget({
    super.key,
    required this.event,
    required this.onTap,
  });

  final IceEventInfo event;
  final VoidCallback onTap;

  @override
  State<IceEventFloatingWidget> createState() => _IceEventFloatingWidgetState();
}

class _IceEventFloatingWidgetState extends State<IceEventFloatingWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pct = widget.event.computedPercent;
    final pillText = widget.event.isCompleted
        ? 'Разбит!'
        : '${pct.toStringAsFixed(1)}%';

    return Semantics(
      label: '${widget.event.title}, $pillText',
      button: true,
      child: GestureDetector(
        key: const ValueKey('ice_event_floating_widget'),
        onTap: widget.onTap,
        child: SizedBox(
          width: 72,
          height: 82,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              // Внешняя ледяная аура
              Positioned(
                top: 2,
                child: Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: IceEventPalette.iceCyan.withValues(alpha: 0.42),
                        blurRadius: 18,
                        spreadRadius: 1,
                      ),
                      BoxShadow(
                        color: IceEventPalette.iceDeep.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
              // Стеклянный squircle с парящим кубом и поднимающимися частицами
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          IceEventPalette.iceHighlight.withValues(alpha: 0.24),
                          IceEventPalette.iceCyan.withValues(alpha: 0.14),
                          IceEventPalette.iceDeep.withValues(alpha: 0.38),
                        ],
                      ),
                      border: Border.all(
                        color: IceEventPalette.iceHighlight.withValues(
                          alpha: 0.55,
                        ),
                        width: 1.1,
                      ),
                    ),
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) {
                        final phase = _controller.value * math.pi * 2;
                        return CustomPaint(
                          painter: _FloatingParticlesPainter(
                            progress: _controller.value,
                          ),
                          foregroundPainter: IceCubePainter(
                            progressPercent: pct,
                            floatPhase: phase,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              // Пилюля прогресса снизу
              Positioned(
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0E7490), Color(0xFF0369A1)],
                    ),
                    border: Border.all(
                      color: IceEventPalette.iceHighlight.withValues(
                        alpha: 0.7,
                      ),
                      width: 0.9,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    pillText,
                    style: const TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingParticlesPainter extends CustomPainter {
  const _FloatingParticlesPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    const seeds = [0.18, 0.36, 0.54, 0.72, 0.86];
    for (var i = 0; i < seeds.length; i++) {
      final t = (progress + i * 0.21) % 1.0;
      final x = size.width * seeds[i] + math.sin(t * math.pi * 2 + i) * 3.5;
      final y = size.height * (1.0 - t);
      final alpha = math.sin(t * math.pi).clamp(0.0, 1.0) * 0.65;
      paint.color = IceEventPalette.iceHighlight.withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), 1.4 + (i % 2) * 0.7, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FloatingParticlesPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
