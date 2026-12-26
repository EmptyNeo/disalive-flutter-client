import 'package:cached_network_image/cached_network_image.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/server_event.dart';
import 'package:disalive/domain/models/upload_file.dart';
import 'package:disalive/presentation/features/server_events/widgets/server_event_date_formatter.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/upload_file_image.dart';
import 'package:flutter/cupertino.dart';

class ServerEventCard extends StatelessWidget {
  const ServerEventCard({
    super.key,
    required this.event,
    this.coverFile,
    this.isPreview = false,
    this.isTogglingInterest = false,
    this.canManage = false,
    this.onTap,
    this.onToggleInterest,
    this.onCopyLink,
    this.onOpenMenu,
    this.onJoinVoiceChannel,
  });

  final ServerEvent event;
  final UploadFile? coverFile;
  final bool isPreview;
  final bool isTogglingInterest;
  final bool canManage;
  final VoidCallback? onTap;
  final VoidCallback? onToggleInterest;
  final VoidCallback? onCopyLink;
  final VoidCallback? onOpenMenu;
  final VoidCallback? onJoinVoiceChannel;

  bool get _hasCover =>
      coverFile != null ||
      (event.coverPath != null && event.coverPath!.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: AppColors.lightGrey,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: event.isActive
              ? AppColors.green.withValues(alpha: 0.45)
              : AppColors.divider.withValues(alpha: 0.7),
          width: event.isActive ? 1.2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_hasCover) _buildCover(),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopRow(),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: EmojiTextParser.parse(
                      event.title,
                      emojiSize: 18,
                      animateEmoji: false,
                    ),
                  ),
                  style: AppText.highTextStyle.copyWith(
                    color: AppColors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (event.description != null &&
                    event.description!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    event.description!.trim(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.greyple,
                      fontSize: 14,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                _buildLocationRow(),
                if (!isPreview) ...[
                  const SizedBox(height: 12),
                  Container(
                    height: 1,
                    color: AppColors.divider.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 10),
                  _buildFooterActions(),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null || isPreview) return card;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: card,
    );
  }

  Widget _buildCover() {
    return AspectRatio(
      aspectRatio: 350 / 140,
      child: coverFile != null
          ? UploadFileImage(
              coverFile!,
              fit: BoxFit.cover,
              width: double.infinity,
              errorBuilder: (_, _, _) => _coverPlaceholder(),
            )
          : CachedNetworkImage(
              imageUrl: event.coverPath!,
              fit: BoxFit.cover,
              width: double.infinity,
              placeholder: (_, _) => _coverPlaceholder(),
              errorWidget: (_, _, _) => _coverPlaceholder(),
            ),
    );
  }

  Widget _coverPlaceholder() => Container(
    color: AppColors.actionGrey,
    alignment: Alignment.center,
    child: Icon(
      CupertinoIcons.calendar,
      color: AppColors.iconGrey,
      size: 28,
    ),
  );

  Widget _buildTopRow() {
    final creator = event.creator;
    return Row(
      children: [
        if (event.isActive) ...[
          _StatusBadge(
            label: 'ИДЁТ СЕЙЧАС',
            color: AppColors.green,
          ),
          const SizedBox(width: 8),
        ] else if (event.isNew) ...[
          _StatusBadge(
            label: 'НОВОЕ',
            color: AppColors.accent,
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Row(
            children: [
              Icon(
                CupertinoIcons.calendar,
                size: 14,
                color: event.isActive ? AppColors.green : AppColors.accent,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  ServerEventDateFormatter.formatRange(
                    event.startsAt,
                    event.endsAt,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.lowTextStyle.copyWith(
                    color: event.isActive ? AppColors.green : AppColors.greyple,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (creator != null) ...[
          const SizedBox(width: 8),
          BuildAvatar(
            url: creator.pathImage,
            wh: 22,
            size: 11,
          ),
        ],
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.person_2_fill,
                size: 12,
                color: AppColors.iconGrey,
              ),
              const SizedBox(width: 4),
              Text(
                '${event.interestedCount}',
                style: AppText.lowTextStyle.copyWith(
                  color: AppColors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLocationRow() {
    return Row(
      children: [
        Icon(
          event.isVoice
              ? CupertinoIcons.mic_fill
              : CupertinoIcons.location_solid,
          size: 15,
          color: AppColors.iconGrey,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: EmojiTextParser.parse(
                event.locationDisplay,
                emojiSize: 14,
                animateEmoji: false,
              ),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.greyple,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (event.isRecurring) ...[
          const SizedBox(width: 8),
          Icon(
            CupertinoIcons.repeat,
            size: 13,
            color: AppColors.iconGrey,
          ),
          const SizedBox(width: 4),
          Text(
            event.recurrence.label,
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.greyple,
              fontSize: 11.5,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFooterActions() {
    final interested = event.isInterested;
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: isTogglingInterest ? null : onToggleInterest,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: interested
                    ? AppColors.green.withValues(alpha: 0.18)
                    : AppColors.actionGrey,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: interested
                      ? AppColors.green.withValues(alpha: 0.6)
                      : AppColors.divider.withValues(alpha: 0.6),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isTogglingInterest)
                    const CupertinoActivityIndicator(radius: 8)
                  else
                    Icon(
                      interested
                          ? CupertinoIcons.bell_fill
                          : CupertinoIcons.bell,
                      size: 15,
                      color: interested ? AppColors.green : AppColors.white,
                    ),
                  const SizedBox(width: 6),
                  Text(
                    interested ? 'Интересно' : 'Интересно',
                    style: AppText.mediumTextStyle.copyWith(
                      color: interested ? AppColors.green : AppColors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _CardIconButton(
          icon: CupertinoIcons.link,
          onTap: onCopyLink,
        ),
        if (canManage && onOpenMenu != null) ...[
          const SizedBox(width: 8),
          _CardIconButton(
            icon: CupertinoIcons.ellipsis,
            onTap: onOpenMenu,
          ),
        ],
        if (event.isActive &&
            event.isVoice &&
            onJoinVoiceChannel != null) ...[
          const SizedBox(width: 8),
          _CardIconButton(
            icon: CupertinoIcons.arrow_right,
            onTap: onJoinVoiceChannel,
            accentColor: AppColors.green,
          ),
        ],
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _CardIconButton extends StatelessWidget {
  const _CardIconButton({
    required this.icon,
    this.onTap,
    this.accentColor,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final accent = accentColor;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: accent != null
              ? accent.withValues(alpha: 0.18)
              : AppColors.actionGrey,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: accent != null
                ? accent.withValues(alpha: 0.6)
                : AppColors.divider.withValues(alpha: 0.6),
          ),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 17, color: accent ?? AppColors.iconGrey),
      ),
    );
  }
}
