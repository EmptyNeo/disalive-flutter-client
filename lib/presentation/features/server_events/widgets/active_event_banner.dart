import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/server_event.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:flutter/cupertino.dart';

class ActiveEventBanner extends StatelessWidget {
  const ActiveEventBanner({
    super.key,
    required this.event,
    required this.onTap,
    required this.onDismiss,
    this.onJoinVoiceChannel,
  });

  final ServerEvent event;
  final VoidCallback onTap;
  final VoidCallback onDismiss;
  final VoidCallback? onJoinVoiceChannel;

  @override
  Widget build(BuildContext context) {
    final showJoinButton =
        event.isActive && event.isVoice && onJoinVoiceChannel != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
          decoration: BoxDecoration(
            color: AppColors.green.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.green.withValues(alpha: 0.45),
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppColors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Text(
                            'ИДЁТ СЕЙЧАС',
                            style: TextStyle(
                              color: AppColors.green,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text.rich(
                        TextSpan(
                          children: EmojiTextParser.parse(
                            event.title,
                            emojiSize: 14,
                            animateEmoji: false,
                          ),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.mediumTextStyle.copyWith(
                          color: AppColors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            event.isVoice
                                ? CupertinoIcons.mic_fill
                                : CupertinoIcons.location_solid,
                            size: 12,
                            color: AppColors.greyple,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: EmojiTextParser.parse(
                                  event.locationDisplay,
                                  emojiSize: 12,
                                  animateEmoji: false,
                                ),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.lowTextStyle.copyWith(
                                color: AppColors.greyple,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(24, 24),
                      onPressed: onDismiss,
                      child: Icon(
                        CupertinoIcons.xmark,
                        size: 14,
                        color: AppColors.iconGrey,
                      ),
                    ),
                    if (showJoinButton)
                      GestureDetector(
                        key: ValueKey('active_event_join_voice_${event.id}'),
                        onTap: onJoinVoiceChannel,
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: AppColors.green.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.green.withValues(alpha: 0.65),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            CupertinoIcons.arrow_right,
                            size: 14,
                            color: AppColors.green,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
