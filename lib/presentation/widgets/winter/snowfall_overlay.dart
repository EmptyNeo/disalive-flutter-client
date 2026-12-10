import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:disalive/app/theme/app_theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';

class _Snowflake {
  const _Snowflake({
    required this.xFrac,
    required this.yStart,
    required this.speedY,
    required this.swayAmp,
    required this.swayFreq,
    required this.phase,
    required this.bucket,
  });

  final double xFrac;
  final double yStart;
  final double speedY;
  final double swayAmp;
  final double swayFreq;
  final double phase;
  final int bucket; // 0 = small, 1 = medium, 2 = large
}

/// Optimized snowfall overlay:
/// - Zero widget rebuilds per frame (repaints directly via [ValueNotifier]).
/// - Batches all flakes into 3 GPU `drawRawPoints` calls using reusable
///   [Float32List] buffers (zero per-frame heap allocations).
/// - Pauses automatically when app goes to background or animations are disabled.
class SnowfallOverlay extends StatefulWidget {
  const SnowfallOverlay({
    super.key,
    required this.enabled,
    this.flakeCount = 34,
  });

  final bool enabled;
  final int flakeCount;

  @override
  State<SnowfallOverlay> createState() => _SnowfallOverlayState();
}

class _SnowfallOverlayState extends State<SnowfallOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final List<_Snowflake> _flakes;
  late final List<Float32List> _buffers;
  final ValueNotifier<double> _elapsed = ValueNotifier<double>(0.0);
  late final Ticker _ticker;
  double _pausedAtSeconds = 0.0;
  bool _appResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final rng = math.Random(202612);
    final counts = [0, 0, 0];
    _flakes = List.generate(widget.flakeCount, (index) {
      final bucket = index % 3;
      counts[bucket]++;
      final sizeFactor = (bucket + 1) / 3.0;
      return _Snowflake(
        xFrac: rng.nextDouble(),
        yStart: rng.nextDouble(),
        speedY: 0.022 + sizeFactor * 0.042 + rng.nextDouble() * 0.014,
        swayAmp: 5.0 + rng.nextDouble() * 12.0,
        swayFreq: 0.45 + rng.nextDouble() * 0.85,
        phase: rng.nextDouble() * math.pi * 2,
        bucket: bucket,
      );
    });
    _buffers = [
      Float32List(counts[0] * 2),
      Float32List(counts[1] * 2),
      Float32List(counts[2] * 2),
    ];
    _ticker = createTicker((elapsed) {
      _elapsed.value = _pausedAtSeconds + elapsed.inMicroseconds / 1000000.0;
    });
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant SnowfallOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) {
      _syncTicker();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  void _syncTicker() {
    final shouldRun = widget.enabled && _appResumed;
    if (shouldRun && !_ticker.isActive) {
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _pausedAtSeconds = _elapsed.value;
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final isDark = AppColors.isDarkMode();

    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          key: const ValueKey('winter_snowfall_overlay'),
          painter: _SnowfallPainter(
            flakes: _flakes,
            buffers: _buffers,
            elapsed: disableAnimations ? null : _elapsed,
            isDark: isDark,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _SnowfallPainter extends CustomPainter {
  _SnowfallPainter({
    required this.flakes,
    required this.buffers,
    required this.elapsed,
    required this.isDark,
  }) : super(repaint: elapsed) {
    final baseColor = isDark
        ? const Color(0xFFEAF6FF)
        : const Color(0xFF7FB8E6);
    final alphaScale = isDark ? 1.0 : 0.75;
    _paints = [
      Paint()
        ..color = baseColor.withValues(alpha: 0.28 * alphaScale)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = false,
      Paint()
        ..color = baseColor.withValues(alpha: 0.46 * alphaScale)
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round,
      Paint()
        ..color = baseColor.withValues(alpha: 0.64 * alphaScale)
        ..strokeWidth = 5.6
        ..strokeCap = StrokeCap.round,
    ];
  }

  final List<_Snowflake> flakes;
  final List<Float32List> buffers;
  final ValueNotifier<double>? elapsed;
  final bool isDark;
  late final List<Paint> _paints;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = elapsed?.value ?? 0.0;
    final w = size.width;
    final h = size.height;
    final offsets = [0, 0, 0];

    for (var i = 0; i < flakes.length; i++) {
      final flake = flakes[i];
      final b = flake.bucket;
      final buf = buffers[b];
      final idx = offsets[b];

      final yFrac = (flake.yStart + t * flake.speedY) % 1.0;
      var x = (flake.xFrac * w + math.sin(t * flake.swayFreq + flake.phase) * flake.swayAmp) % w;
      if (x < 0) x += w;

      buf[idx] = x;
      buf[idx + 1] = yFrac * h;
      offsets[b] = idx + 2;
    }

    for (var b = 0; b < 3; b++) {
      if (offsets[b] > 0) {
        canvas.drawRawPoints(ui.PointMode.points, buffers[b], _paints[b]);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SnowfallPainter oldDelegate) {
    return oldDelegate.isDark != isDark || oldDelegate.elapsed != elapsed;
  }
}
