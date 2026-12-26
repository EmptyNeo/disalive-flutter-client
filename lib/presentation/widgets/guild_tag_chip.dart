import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/guild_tag_badge.dart';
import 'package:disalive/domain/models/guild_tag.dart';
import 'package:disalive/presentation/features/guild_tag/guild_tag_server_card_sheet.dart';
import 'package:disalive/presentation/utils/ui/color_service.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;

class GuildTagBadgeIcon extends StatefulWidget {
  const GuildTagBadgeIcon({
    super.key,
    required this.badge,
    required this.color,
    this.size = 14,
  });

  final GuildTagBadge badge;
  final Color color;
  final double size;

  static final Map<String, String?> _svgCache = {};
  static final Map<String, Future<String?>> _inFlight = {};

  static Future<String?> _fetchSvg(String url) {
    if (_svgCache.containsKey(url)) {
      return Future.value(_svgCache[url]);
    }
    return _inFlight.putIfAbsent(url, () async {
      try {
        final response = await http.get(Uri.parse(url));
        if (response.statusCode == 200 &&
            response.body.contains('<svg')) {
          _svgCache[url] = response.body;
          return response.body;
        }
      } catch (_) {
        // Fallback to vector Cupertino icon
      } finally {
        _inFlight.remove(url);
      }
      return null;
    });
  }

  static IconData fallbackIconFor(GuildTagBadge badge) {
    switch (badge) {
      case GuildTagBadge.shield:
        return CupertinoIcons.shield_fill;
      case GuildTagBadge.crown:
        return CupertinoIcons.rosette;
      case GuildTagBadge.flame:
        return CupertinoIcons.flame_fill;
      case GuildTagBadge.bolt:
        return CupertinoIcons.bolt_fill;
      case GuildTagBadge.star:
        return CupertinoIcons.star_fill;
      case GuildTagBadge.sword:
        return CupertinoIcons.hammer_fill;
      case GuildTagBadge.heart:
        return CupertinoIcons.heart_fill;
      case GuildTagBadge.leaf:
        return CupertinoIcons.tree;
      case GuildTagBadge.moon:
        return CupertinoIcons.moon_fill;
      case GuildTagBadge.gem:
        return CupertinoIcons.hexagon_fill;
      case GuildTagBadge.paw:
        return CupertinoIcons.paw;
      case GuildTagBadge.rocket:
        return CupertinoIcons.rocket_fill;
      case GuildTagBadge.skull:
        return CupertinoIcons.exclamationmark_octagon_fill;
      case GuildTagBadge.music:
        return CupertinoIcons.music_note_2;
      case GuildTagBadge.gamepad:
        return CupertinoIcons.game_controller_solid;
      case GuildTagBadge.code:
        return CupertinoIcons.chevron_left_slash_chevron_right;
    }
  }

  @override
  State<GuildTagBadgeIcon> createState() => _GuildTagBadgeIconState();
}

class _GuildTagBadgeIconState extends State<GuildTagBadgeIcon> {
  String? _svgData;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant GuildTagBadgeIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.badge != widget.badge) {
      _load();
    }
  }

  void _load() {
    final url = widget.badge.imageUrl;
    if (url.isEmpty) {
      _svgData = null;
      return;
    }
    if (GuildTagBadgeIcon._svgCache.containsKey(url)) {
      _svgData = GuildTagBadgeIcon._svgCache[url];
      return;
    }
    _svgData = null;
    GuildTagBadgeIcon._fetchSvg(url).then((svg) {
      if (mounted && widget.badge.imageUrl == url && svg != null) {
        setState(() => _svgData = svg);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final svg = _svgData;
    if (svg != null && svg.isNotEmpty) {
      return SvgPicture.string(
        svg,
        width: widget.size,
        height: widget.size,
        theme: SvgTheme(currentColor: widget.color),
      );
    }

    return Icon(
      GuildTagBadgeIcon.fallbackIconFor(widget.badge),
      size: widget.size,
      color: widget.color,
    );
  }
}

class GuildTagChip extends StatelessWidget {
  const GuildTagChip({
    super.key,
    required this.tag,
    this.compact = false,
    this.interactive = true,
    this.onTap,
  });

  final GuildTag tag;
  final bool compact;
  final bool interactive;
  final VoidCallback? onTap;

  static Color parseTagColor(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const Color(0xFF0E6EE2);
    return ColorService.parseColor(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    if (tag.tag.trim().isEmpty) return const SizedBox.shrink();

    final badgeColor = parseTagColor(tag.color);
    final height = compact ? 18.5 : 20.0;
    final iconSize = compact ? 12.0 : 13.0;
    final fontSize = compact ? 10.5 : 11.0;

    final chip = Container(
      key: ValueKey('guild_tag_chip_${tag.serverId}_${tag.tag}'),
      height: height,
      padding: EdgeInsets.symmetric(horizontal: compact ? 5 : 6),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: AppColors.white.withValues(alpha: 0.14),
          width: 0.75,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GuildTagBadgeIcon(
            badge: tag.badgeEnum,
            color: badgeColor,
            size: iconSize,
          ),
          const SizedBox(width: 3),
          Text(
            tag.tag.toUpperCase(),
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: AppColors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              height: 1.0,
              letterSpacing: 0.25,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );

    if (!interactive) return chip;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap:
          onTap ??
          () => GuildTagServerCardSheet.show(
            context,
            serverId: tag.serverId,
            initialTag: tag,
          ),
      child: chip,
    );
  }
}
