import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;

class SvgKeyframeStop {
  const SvgKeyframeStop({
    required this.offset,
    this.scale,
    this.rotateDeg,
    this.translateX,
    this.translateY,
    this.opacity,
  });

  final double offset;
  final double? scale;
  final double? rotateDeg;
  final double? translateX;
  final double? translateY;
  final double? opacity;
}

class SvgLayerAnimation {
  const SvgLayerAnimation({
    required this.stops,
    required this.durationSeconds,
    this.delaySeconds = 0,
    this.reverse = false,
    this.steps,
    this.curve = Curves.easeInOut,
  });

  final List<SvgKeyframeStop> stops;
  final double durationSeconds;
  final double delaySeconds;
  final bool reverse;
  final int? steps;
  final Curve curve;

  ({
    double scale,
    double rotateDeg,
    double translateX,
    double translateY,
    double opacity,
  }) evaluate(double elapsedSeconds) {
    if (stops.isEmpty || durationSeconds <= 0) {
      return (
        scale: 1.0,
        rotateDeg: 0.0,
        translateX: 0.0,
        translateY: 0.0,
        opacity: 1.0,
      );
    }

    double t;
    final shifted = elapsedSeconds - delaySeconds;
    if (shifted < 0) {
      t = reverse ? 1.0 : 0.0;
    } else {
      t = (shifted % durationSeconds) / durationSeconds;
      if (reverse) t = 1.0 - t;
    }

    if (steps != null && steps! > 0) {
      t = (t * steps!).floor() / steps!;
    }

    SvgKeyframeStop prev = stops.first;
    SvgKeyframeStop next = stops.last;
    for (var i = 0; i < stops.length - 1; i++) {
      if (t >= stops[i].offset && t <= stops[i + 1].offset) {
        prev = stops[i];
        next = stops[i + 1];
        break;
      }
    }

    final span = next.offset - prev.offset;
    final rawFrac = span <= 0 ? 0.0 : ((t - prev.offset) / span).clamp(0.0, 1.0);
    final frac = steps != null ? rawFrac : curve.transform(rawFrac);

    double lerpOpt(double? a, double? b, double fallback) {
      final start = a ?? b ?? fallback;
      final end = b ?? a ?? fallback;
      return start + (end - start) * frac;
    }

    return (
      scale: lerpOpt(prev.scale, next.scale, 1.0),
      rotateDeg: lerpOpt(prev.rotateDeg, next.rotateDeg, 0.0),
      translateX: lerpOpt(prev.translateX, next.translateX, 0.0),
      translateY: lerpOpt(prev.translateY, next.translateY, 0.0),
      opacity: lerpOpt(prev.opacity, next.opacity, 1.0),
    );
  }
}

class ParsedSvgLayer {
  const ParsedSvgLayer({
    required this.svgMarkup,
    required this.originX,
    required this.originY,
    this.animations = const [],
  });

  final String svgMarkup;
  final double originX;
  final double originY;
  final List<SvgLayerAnimation> animations;

  bool get isAnimated => animations.isNotEmpty;
}

class ParsedAnimatedSvg {
  const ParsedAnimatedSvg({
    required this.viewBoxWidth,
    required this.viewBoxHeight,
    required this.layers,
  });

  final double viewBoxWidth;
  final double viewBoxHeight;
  final List<ParsedSvgLayer> layers;

  bool get hasAnimations => layers.any((layer) => layer.isAnimated);

  static ParsedAnimatedSvg parse(String rawSvg) {
    final svgTagMatch = RegExp(
      r'<svg\b([^>]*)>',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(rawSvg);
    final svgAttrs = svgTagMatch?.group(1) ?? '';

    var vbWidth = 120.0;
    var vbHeight = 120.0;
    final vbMatch = RegExp(
      r'viewBox\s*=\s*"([^"]+)"',
      caseSensitive: false,
    ).firstMatch(svgAttrs);
    if (vbMatch != null) {
      final nums = vbMatch
          .group(1)!
          .trim()
          .split(RegExp(r'[\s,]+'))
          .map(double.tryParse)
          .whereType<double>()
          .toList();
      if (nums.length == 4 && nums[2] > 0 && nums[3] > 0) {
        vbWidth = nums[2];
        vbHeight = nums[3];
      }
    }

    final styleBuffer = StringBuffer();
    for (final match in RegExp(
      r'<style\b[^>]*>(.*?)</style>',
      caseSensitive: false,
      dotAll: true,
    ).allMatches(rawSvg)) {
      styleBuffer.writeln(match.group(1) ?? '');
    }

    final css = _stripMediaBlocks(styleBuffer.toString());
    final keyframes = _parseKeyframes(css);
    final classRules = _parseClassRules(css, keyframes, vbWidth / 2, vbHeight / 2);

    if (classRules.isEmpty) {
      return ParsedAnimatedSvg(
        viewBoxWidth: vbWidth,
        viewBoxHeight: vbHeight,
        layers: [
          ParsedSvgLayer(
            svgMarkup: rawSvg,
            originX: vbWidth / 2,
            originY: vbHeight / 2,
          ),
        ],
      );
    }

    final defsBuffer = StringBuffer();
    for (final match in RegExp(
      r'<defs\b[^>]*>.*?</defs>',
      caseSensitive: false,
      dotAll: true,
    ).allMatches(rawSvg)) {
      defsBuffer.writeln(match.group(0) ?? '');
    }
    final defsMarkup = defsBuffer.toString();

    final bodyStart = svgTagMatch?.end ?? 0;
    final bodyEnd = rawSvg.lastIndexOf(RegExp(r'</svg>', caseSensitive: false));
    if (bodyEnd <= bodyStart) {
      return ParsedAnimatedSvg(
        viewBoxWidth: vbWidth,
        viewBoxHeight: vbHeight,
        layers: [
          ParsedSvgLayer(
            svgMarkup: rawSvg,
            originX: vbWidth / 2,
            originY: vbHeight / 2,
          ),
        ],
      );
    }

    var body = rawSvg.substring(bodyStart, bodyEnd);
    body = body.replaceAll(
      RegExp(r'<style\b[^>]*>.*?</style>', caseSensitive: false, dotAll: true),
      '',
    );
    body = body.replaceAll(
      RegExp(r'<defs\b[^>]*>.*?</defs>', caseSensitive: false, dotAll: true),
      '',
    );
    body = body.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

    final topElements = _extractTopLevelElements(body);
    final layers = <ParsedSvgLayer>[];
    final staticBatch = StringBuffer();

    void flushStatic() {
      final markup = staticBatch.toString().trim();
      if (markup.isEmpty) return;
      layers.add(
        ParsedSvgLayer(
          svgMarkup: '<svg$svgAttrs>$defsMarkup$markup</svg>',
          originX: vbWidth / 2,
          originY: vbHeight / 2,
        ),
      );
      staticBatch.clear();
    }

    for (final element in topElements) {
      final classMatch = RegExp(
        r'''\bclass\s*=\s*"([^"]+)"''',
      ).firstMatch(element);
      final classes = classMatch == null
          ? const <String>[]
          : classMatch.group(1)!.trim().split(RegExp(r'\s+'));

      final animations = <SvgLayerAnimation>[];
      double originX = vbWidth / 2;
      double originY = vbHeight / 2;
      var hasCustomOrigin = false;

      for (final className in classes) {
        final rule = classRules[className];
        if (rule == null) continue;
        animations.addAll(rule.animations);
        if (rule.hasOrigin && !hasCustomOrigin) {
          originX = rule.originX;
          originY = rule.originY;
          hasCustomOrigin = true;
        }
      }

      if (animations.isEmpty) {
        staticBatch.writeln(element);
      } else {
        flushStatic();
        layers.add(
          ParsedSvgLayer(
            svgMarkup: '<svg$svgAttrs>$defsMarkup$element</svg>',
            originX: originX,
            originY: originY,
            animations: animations,
          ),
        );
      }
    }
    flushStatic();

    if (layers.isEmpty) {
      return ParsedAnimatedSvg(
        viewBoxWidth: vbWidth,
        viewBoxHeight: vbHeight,
        layers: [
          ParsedSvgLayer(
            svgMarkup: rawSvg,
            originX: vbWidth / 2,
            originY: vbHeight / 2,
          ),
        ],
      );
    }

    return ParsedAnimatedSvg(
      viewBoxWidth: vbWidth,
      viewBoxHeight: vbHeight,
      layers: layers,
    );
  }

  static String _stripMediaBlocks(String css) {
    final result = StringBuffer();
    var i = 0;
    while (i < css.length) {
      if (css.startsWith('@media', i)) {
        final braceIndex = css.indexOf('{', i);
        if (braceIndex == -1) break;
        var depth = 0;
        var j = braceIndex;
        while (j < css.length) {
          if (css[j] == '{') depth++;
          if (css[j] == '}') {
            depth--;
            if (depth == 0) {
              j++;
              break;
            }
          }
          j++;
        }
        i = j;
      } else {
        result.write(css[i]);
        i++;
      }
    }
    return result.toString();
  }

  static Map<String, List<SvgKeyframeStop>> _parseKeyframes(String css) {
    final map = <String, List<SvgKeyframeStop>>{};
    final kfRegex = RegExp(
      r'@keyframes\s+([\w-]+)\s*\{((?:[^{}]|\{[^{}]*\})*)\}',
      dotAll: true,
    );

    for (final match in kfRegex.allMatches(css)) {
      final name = match.group(1)!;
      final body = match.group(2)!;
      final stops = <SvgKeyframeStop>[];

      for (final block in RegExp(r'([^{}]+)\{([^{}]*)\}').allMatches(body)) {
        final selectors = block.group(1)!.split(',');
        final declarations = block.group(2)!;

        double? scale;
        double? rotateDeg;
        double? translateX;
        double? translateY;
        double? opacity;

        final opacityMatch = RegExp(
          r'opacity\s*:\s*([0-9.]+)',
        ).firstMatch(declarations);
        if (opacityMatch != null) {
          opacity = double.tryParse(opacityMatch.group(1)!);
        }

        final transformMatch = RegExp(
          r'transform\s*:\s*([^;]+)',
        ).firstMatch(declarations);
        if (transformMatch != null) {
          final tf = transformMatch.group(1)!;
          final scaleMatch = RegExp(
            r'scale\(\s*([+-]?[0-9.]+)',
          ).firstMatch(tf);
          if (scaleMatch != null) {
            scale = double.tryParse(scaleMatch.group(1)!);
          }
          final rotateMatch = RegExp(
            r'rotate\(\s*([+-]?[0-9.]+)deg\s*\)',
          ).firstMatch(tf);
          if (rotateMatch != null) {
            rotateDeg = double.tryParse(rotateMatch.group(1)!);
          }
          final txMatch = RegExp(
            r'translateX\(\s*([+-]?[0-9.]+)(?:px)?\s*\)',
          ).firstMatch(tf);
          if (txMatch != null) {
            translateX = double.tryParse(txMatch.group(1)!);
          }
          final tyMatch = RegExp(
            r'translateY\(\s*([+-]?[0-9.]+)(?:px)?\s*\)',
          ).firstMatch(tf);
          if (tyMatch != null) {
            translateY = double.tryParse(tyMatch.group(1)!);
          }
          final txyMatch = RegExp(
            r'translate\(\s*([+-]?[0-9.]+)(?:px)?\s*,\s*([+-]?[0-9.]+)(?:px)?\s*\)',
          ).firstMatch(tf);
          if (txyMatch != null) {
            translateX = double.tryParse(txyMatch.group(1)!);
            translateY = double.tryParse(txyMatch.group(2)!);
          }
        }

        for (final rawSel in selectors) {
          final sel = rawSel.trim().toLowerCase();
          double? offset;
          if (sel == 'from') {
            offset = 0.0;
          } else if (sel == 'to') {
            offset = 1.0;
          } else if (sel.endsWith('%')) {
            final pct = double.tryParse(sel.substring(0, sel.length - 1));
            if (pct != null) offset = (pct / 100.0).clamp(0.0, 1.0);
          }
          if (offset != null) {
            stops.add(
              SvgKeyframeStop(
                offset: offset,
                scale: scale,
                rotateDeg: rotateDeg,
                translateX: translateX,
                translateY: translateY,
                opacity: opacity,
              ),
            );
          }
        }
      }

      if (stops.isNotEmpty) {
        stops.sort((a, b) => a.offset.compareTo(b.offset));
        map[name] = stops;
      }
    }
    return map;
  }

  static Map<
    String,
    ({
      double originX,
      double originY,
      bool hasOrigin,
      List<SvgLayerAnimation> animations,
    })
  > _parseClassRules(
    String css,
    Map<String, List<SvgKeyframeStop>> keyframes,
    double defaultOriginX,
    double defaultOriginY,
  ) {
    final stripped = css.replaceAll(
      RegExp(
        r'@keyframes\s+[\w-]+\s*\{(?:[^{}]|\{[^{}]*\})*\}',
        dotAll: true,
      ),
      '',
    );

    final rules = <
      String,
      ({
        double originX,
        double originY,
        bool hasOrigin,
        List<SvgLayerAnimation> animations,
      })
    >{};

    for (final match in RegExp(r'\.([\w-]+)\s*\{([^{}]*)\}').allMatches(stripped)) {
      final className = match.group(1)!;
      final body = match.group(2)!;

      var originX = defaultOriginX;
      var originY = defaultOriginY;
      var hasOrigin = false;
      final originMatch = RegExp(
        r'transform-origin\s*:\s*([+-]?[0-9.]+)(?:px)?\s+([+-]?[0-9.]+)(?:px)?',
      ).firstMatch(body);
      if (originMatch != null) {
        final ox = double.tryParse(originMatch.group(1)!);
        final oy = double.tryParse(originMatch.group(2)!);
        if (ox != null && oy != null) {
          originX = ox;
          originY = oy;
          hasOrigin = true;
        }
      }

      final animations = <SvgLayerAnimation>[];
      final animMatch = RegExp(r'animation\s*:\s*([^;]+)').firstMatch(body);
      if (animMatch != null) {
        for (final part in _splitTopLevelCommas(animMatch.group(1)!)) {
          final parsed = _parseAnimationShorthand(part, keyframes);
          if (parsed != null) animations.add(parsed);
        }
      }

      if (animations.isNotEmpty) {
        rules[className] = (
          originX: originX,
          originY: originY,
          hasOrigin: hasOrigin,
          animations: animations,
        );
      }
    }

    return rules;
  }

  static List<String> _splitTopLevelCommas(String input) {
    final parts = <String>[];
    final current = StringBuffer();
    var depth = 0;
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (ch == '(') depth++;
      if (ch == ')' && depth > 0) depth--;
      if (ch == ',' && depth == 0) {
        parts.add(current.toString().trim());
        current.clear();
      } else {
        current.write(ch);
      }
    }
    final tail = current.toString().trim();
    if (tail.isNotEmpty) parts.add(tail);
    return parts;
  }

  static SvgLayerAnimation? _parseAnimationShorthand(
    String spec,
    Map<String, List<SvgKeyframeStop>> keyframes,
  ) {
    final trimmed = spec.trim();
    if (trimmed.isEmpty || trimmed == 'none') return null;

    int? steps;
    final stepsMatch = RegExp(r'steps\(\s*(\d+)').firstMatch(trimmed);
    if (stepsMatch != null) {
      steps = int.tryParse(stepsMatch.group(1)!);
    }

    final clean = trimmed.replaceAll(RegExp(r'steps\([^)]*\)'), ' ');
    final tokens = clean.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);

    String? kfName;
    final times = <double>[];
    var reverse = false;
    Curve curve = Curves.easeInOut;

    for (final token in tokens) {
      final lower = token.toLowerCase();
      final timeMatch = RegExp(r'^(\d*\.?\d+)(ms|s)$').firstMatch(lower);
      if (timeMatch != null) {
        final value = double.tryParse(timeMatch.group(1)!);
        if (value != null) {
          times.add(timeMatch.group(2) == 'ms' ? value / 1000.0 : value);
        }
        continue;
      }
      if (lower == 'linear') {
        curve = Curves.linear;
      } else if (lower == 'ease-in-out') {
        curve = Curves.easeInOut;
      } else if (lower == 'ease-in') {
        curve = Curves.easeIn;
      } else if (lower == 'ease-out') {
        curve = Curves.easeOut;
      } else if (lower == 'ease') {
        curve = Curves.ease;
      } else if (lower == 'reverse') {
        reverse = true;
      } else if (lower == 'infinite' ||
          lower == 'normal' ||
          lower == 'alternate' ||
          lower == 'forwards' ||
          lower == 'both') {
        continue;
      } else if (keyframes.containsKey(token)) {
        kfName = token;
      }
    }

    if (kfName == null || times.isEmpty) return null;
    return SvgLayerAnimation(
      stops: keyframes[kfName]!,
      durationSeconds: times[0],
      delaySeconds: times.length > 1 ? times[1] : 0.0,
      reverse: reverse,
      steps: steps,
      curve: curve,
    );
  }

  static List<String> _extractTopLevelElements(String body) {
    final elements = <String>[];
    var i = 0;
    while (i < body.length) {
      final start = body.indexOf('<', i);
      if (start == -1) break;
      if (start + 1 < body.length && body[start + 1] == '/') {
        i = body.indexOf('>', start);
        if (i == -1) break;
        i++;
        continue;
      }
      final tagEnd = body.indexOf('>', start);
      if (tagEnd == -1) break;

      final openingTag = body.substring(start, tagEnd + 1);
      if (openingTag.endsWith('/>')) {
        elements.add(openingTag);
        i = tagEnd + 1;
        continue;
      }

      final tagNameMatch = RegExp(r'^<([\w:-]+)').firstMatch(openingTag);
      if (tagNameMatch == null) {
        i = tagEnd + 1;
        continue;
      }
      final tagName = tagNameMatch.group(1)!;
      var depth = 1;
      var cursor = tagEnd + 1;
      final tagRegex = RegExp('<(/?)$tagName\\b[^>]*>');
      while (depth > 0 && cursor < body.length) {
        final next = tagRegex.firstMatch(body.substring(cursor));
        if (next == null) {
          cursor = body.length;
          break;
        }
        final fullMatch = next.group(0)!;
        final isClosing = next.group(1) == '/';
        final isSelfClosing = fullMatch.endsWith('/>');
        if (isClosing) {
          depth--;
        } else if (!isSelfClosing) {
          depth++;
        }
        cursor += next.end;
      }
      elements.add(body.substring(start, cursor));
      i = cursor;
    }
    return elements;
  }
}

class AnimatedSvgDecoration extends StatefulWidget {
  const AnimatedSvgDecoration({
    super.key,
    required this.url,
    required this.size,
  });

  final String url;
  final double size;

  static final Map<String, ParsedAnimatedSvg> _parsedCache = {};
  static final Map<String, Future<ParsedAnimatedSvg?>> _inFlight = {};

  static void clearCache() {
    _parsedCache.clear();
    _inFlight.clear();
  }

  @override
  State<AnimatedSvgDecoration> createState() => _AnimatedSvgDecorationState();
}

class _AnimatedSvgDecorationState extends State<AnimatedSvgDecoration>
    with SingleTickerProviderStateMixin {
  ParsedAnimatedSvg? _parsed;
  Ticker? _ticker;
  double _elapsedSeconds = 0.0;

  @override
  void initState() {
    super.initState();
    _loadSvg(widget.url);
  }

  @override
  void didUpdateWidget(covariant AnimatedSvgDecoration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _stopTicker();
      _parsed = null;
      _elapsedSeconds = 0.0;
      _loadSvg(widget.url);
    }
  }

  @override
  void dispose() {
    _stopTicker();
    super.dispose();
  }

  void _stopTicker() {
    _ticker?.stop();
    _ticker?.dispose();
    _ticker = null;
  }

  void _ensureTicker() {
    if (_ticker != null || _parsed?.hasAnimations != true) return;
    _ticker = createTicker((elapsed) {
      if (!mounted) return;
      setState(() {
        _elapsedSeconds = elapsed.inMicroseconds / 1000000.0;
      });
    })..start();
  }

  Future<void> _loadSvg(String url) async {
    final cached = AnimatedSvgDecoration._parsedCache[url];
    if (cached != null) {
      _parsed = cached;
      if (mounted) {
        _ensureTicker();
        setState(() {});
      }
      return;
    }

    final future = AnimatedSvgDecoration._inFlight.putIfAbsent(url, () async {
      try {
        final response = await http.get(Uri.parse(url));
        if (response.statusCode != 200 || response.body.trim().isEmpty) {
          return null;
        }
        final parsed = ParsedAnimatedSvg.parse(response.body);
        AnimatedSvgDecoration._parsedCache[url] = parsed;
        return parsed;
      } catch (_) {
        return null;
      } finally {
        AnimatedSvgDecoration._inFlight.remove(url);
      }
    });

    final result = await future;
    if (!mounted || widget.url != url || result == null) return;
    _parsed = result;
    _ensureTicker();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parsed;
    if (parsed == null) return const SizedBox.shrink();

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final scaleX = widget.size / parsed.viewBoxWidth;
    final scaleY = widget.size / parsed.viewBoxHeight;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < parsed.layers.length; i++)
            _buildLayer(
              parsed.layers[i],
              scaleX: scaleX,
              scaleY: scaleY,
              animate: !reduceMotion && parsed.layers[i].isAnimated,
            ),
        ],
      ),
    );
  }

  Widget _buildLayer(
    ParsedSvgLayer layer, {
    required double scaleX,
    required double scaleY,
    required bool animate,
  }) {
    final picture = SvgPicture.string(
      layer.svgMarkup,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      placeholderBuilder: (_) => const SizedBox.shrink(),
    );

    if (!animate) return picture;

    var scale = 1.0;
    var rotateDeg = 0.0;
    var tx = 0.0;
    var ty = 0.0;
    var opacity = 1.0;

    for (final anim in layer.animations) {
      final value = anim.evaluate(_elapsedSeconds);
      scale *= value.scale;
      rotateDeg += value.rotateDeg;
      tx += value.translateX;
      ty += value.translateY;
      opacity *= value.opacity;
    }

    final pivotX = layer.originX * scaleX;
    final pivotY = layer.originY * scaleY;
    final matrix = Matrix4.identity()
      ..translateByDouble(pivotX + tx * scaleX, pivotY + ty * scaleY, 0, 1)
      ..rotateZ(rotateDeg * math.pi / 180.0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-pivotX, -pivotY, 0, 1);

    Widget child = Transform(transform: matrix, child: picture);
    if (opacity < 0.999) {
      child = Opacity(opacity: opacity.clamp(0.0, 1.0), child: child);
    }
    return child;
  }
}
