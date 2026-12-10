import 'package:disalive/presentation/widgets/upload_file_image.dart';
import 'package:disalive/domain/models/upload_file.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/constants/assets.dart';
import 'package:disalive/domain/enums/chat_type.dart';
import 'package:disalive/domain/enums/user_status.dart';
import 'package:disalive/presentation/widgets/animated_svg_decoration.dart';
import 'package:disalive/presentation/widgets/status_dot.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shimmer/shimmer.dart';

class BuildAvatar extends StatefulWidget {
  final String? url;
  final String? decorationUrl;
  final UploadFile? file;
  final double wh;
  final double size;
  final UserStatus? status;
  final double statusSize;
  final double statusPosition;
  final double statusRingWidth;

  final bool isBookmark;
  final bool isGroup;
  final ChatType? chatType;

  const BuildAvatar({
    super.key,
    this.url,
    this.decorationUrl,
    this.file,
    this.isBookmark = false,
    this.isGroup = false,
    this.chatType,
    required this.wh,
    required this.size,
    this.status,
    this.statusSize = 8,
    this.statusPosition = 0,
    this.statusRingWidth = 3,
  });

  @override
  State<BuildAvatar> createState() => _BuildAvatarState();
}

class _BuildAvatarState extends State<BuildAvatar> {
  bool _hasError = false;

  @override
  void didUpdateWidget(covariant BuildAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      setState(() {
        _hasError = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasValidUrl = widget.url != null && widget.url!.isNotEmpty;
    final hasDefaultImage =
        (widget.url?.endsWith(AppAssets.defaultUserImage) ?? false) ||
        (widget.url?.endsWith(AppAssets.defaultGroupImage) ?? false);

    final hasStatus = widget.status != null;
    final hasDecoration =
        widget.decorationUrl != null &&
        widget.decorationUrl!.isNotEmpty &&
        !widget.isGroup &&
        !widget.isBookmark &&
        widget.chatType != ChatType.service;
    final decorationSize = widget.wh * 1.2;
    final decorationOffset = (widget.wh - decorationSize) / 2;

    final notchCenter = Offset(
      widget.wh - widget.statusPosition - widget.statusSize / 2,
      widget.wh - widget.statusPosition - widget.statusSize / 2,
    );
    final notchRadius = widget.statusSize / 2 + widget.statusRingWidth;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipPath(
          clipper: hasStatus
              ? _AvatarNotchClipper(center: notchCenter, radius: notchRadius)
              : const _CircleClipper(),
          child: Container(
            width: widget.wh,
            height: widget.wh,
            color: AppColors.blurple,
            child: _buildImage(hasValidUrl, hasDefaultImage),
          ),
        ),
        if (hasDecoration)
          Positioned(
            left: decorationOffset,
            top: decorationOffset,
            width: decorationSize,
            height: decorationSize,
            child: IgnorePointer(
              child: hasStatus
                  ? ClipPath(
                      clipper: _DecorationNotchClipper(
                        center: Offset(
                          notchCenter.dx - decorationOffset,
                          notchCenter.dy - decorationOffset,
                        ),
                        radius: notchRadius,
                      ),
                      child: AnimatedSvgDecoration(
                        key: ValueKey(
                          'avatar_decoration_${widget.decorationUrl}',
                        ),
                        url: widget.decorationUrl!,
                        size: decorationSize,
                      ),
                    )
                  : AnimatedSvgDecoration(
                      key: ValueKey(
                        'avatar_decoration_${widget.decorationUrl}',
                      ),
                      url: widget.decorationUrl!,
                      size: decorationSize,
                    ),
            ),
          ),
        if (hasStatus)
          Positioned(
            bottom: widget.statusPosition,
            right: widget.statusPosition,
            // Без обёртки-контейнера с цветом фона: зазор вокруг кружка —
            // это вырезанная дырка выше, а не что-то, что рисует сам
            // StatusDot, поэтому его собственный фон делаем прозрачным.
            child: StatusDot(
              status: widget.status ?? UserStatus.offline,
              size: widget.statusSize,
              backgroundColor: CupertinoColors.transparent,
            ),
          ),
      ],
    );
  }

  Widget _buildShimmer() {
    final isDark = AppColors.isDarkMode();

    // Подбираем цвета так, чтобы highlight был всегда светлее baseColor
    final baseColor = isDark ? AppColors.actionGrey : AppColors.lightGrey;
    final highlightColor = isDark
        ? AppColors.mainGrey
        : CupertinoColors.white.withValues(alpha: 0.7);

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      period: const Duration(milliseconds: 1200),
      child: Container(
        width: double.infinity,
        height: double.infinity,
        color: baseColor,
      ),
    );
  }

  Widget _buildImage(bool hasValidUrl, bool hasDefaultImage) {
    if (widget.chatType == ChatType.service) {
      return Image.asset('assets/icons/icon.png', fit: BoxFit.cover);
    }
    if (widget.isBookmark) {
      return SvgPicture.asset(
        AppAssets.bookmarkIcon,
        width: widget.wh,
        height: widget.wh,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Center(
            child: Icon(
              CupertinoIcons.bookmark_solid,
              color: AppColors.onBlurple,
              size: widget.size,
            ),
          );
        },
      );
    }

    if (widget.file != null) {
      return UploadFileImage(
        widget.file!,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return defaultAvatar(
            !widget.isGroup
                ? CupertinoIcons.person_solid
                : CupertinoIcons.person_3_fill,
          );
        },
      );
    }

    if (!hasValidUrl || hasDefaultImage || _hasError) {
      return defaultAvatar(
        !widget.isGroup
            ? CupertinoIcons.person_solid
            : CupertinoIcons.person_3_fill,
      );
    }

    return CachedNetworkImage(
      imageUrl: Domain.transformUrl(widget.url!),
      fit: BoxFit.cover,
      placeholder: (context, url) => _buildShimmer(),
      errorWidget: (context, url, error) {
        return defaultAvatar(
          !widget.isGroup
              ? CupertinoIcons.person_solid
              : CupertinoIcons.person_3_fill,
        );
      },
      fadeInDuration: const Duration(milliseconds: 200),
      fadeOutDuration: const Duration(milliseconds: 200),
      cacheKey: widget.url,
      maxWidthDiskCache: 1000,
      maxHeightDiskCache: 1000,
    );
  }

  Widget defaultAvatar(IconData icon) {
    return Center(
      child: Icon(icon, color: AppColors.onBlurple, size: widget.size),
    );
  }
}

class _AvatarNotchClipper extends CustomClipper<Path> {
  const _AvatarNotchClipper({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) {
    final avatarPath = Path()
      ..addOval(Rect.fromLTWH(0, 0, size.width, size.height));
    final notchPath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    return Path.combine(PathOperation.difference, avatarPath, notchPath);
  }

  @override
  bool shouldReclip(covariant _AvatarNotchClipper oldClipper) {
    return oldClipper.center != center || oldClipper.radius != radius;
  }
}

/// Обычная круглая обрезка — когда статуса нет, "укус" вырезать не из чего.
class _CircleClipper extends CustomClipper<Path> {
  const _CircleClipper();

  @override
  Path getClip(Size size) {
    return Path()..addOval(Rect.fromLTWH(0, 0, size.width, size.height));
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Вырезает только "укус" под индикатор статуса из области украшения,
/// сохраняя выступающие за круг аватара элементы (ушки, корону, частицы).
class _DecorationNotchClipper extends CustomClipper<Path> {
  const _DecorationNotchClipper({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) {
    // Берём область с запасом, чтобы анимированные элементы (scale/translate)
    // не обрезались по границам квадрата, а вырезался только кружок статуса.
    const pad = 40.0;
    final outer = Path()
      ..addRect(
        Rect.fromLTRB(-pad, -pad, size.width + pad, size.height + pad),
      );
    final notch = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    return Path.combine(PathOperation.difference, outer, notch);
  }

  @override
  bool shouldReclip(covariant _DecorationNotchClipper oldClipper) {
    return oldClipper.center != center || oldClipper.radius != radius;
  }
}
