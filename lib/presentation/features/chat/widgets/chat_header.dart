import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/chat_type.dart';
import 'package:disalive/domain/enums/user_status.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/utils/ui/util_text.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/service_verified_badge.dart';
import 'package:disalive/presentation/widgets/buttons/glass_icon_button.dart';
import 'package:disalive/presentation/widgets/winter/winter_frost_decorator.dart';
import 'package:flutter/cupertino.dart';

const double _kFloatingPanelMargin = 8;

class ChatHeader extends StatefulWidget {
  final Chat chat;
  final bool isReconnect;
  final List<String> typingNames;
  final VoidCallback? onTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onCallTap;
  final VoidCallback? onVideoCallTap;
  final VoidCallback? onPinnedTap;
  final bool hasActiveCall;
  final bool isCurrentCall;

  const ChatHeader({
    super.key,
    required this.chat,
    required this.isReconnect,
    this.typingNames = const [],
    this.onTap,
    this.onSearchTap,
    this.onCallTap,
    this.onVideoCallTap,
    this.onPinnedTap,
    this.hasActiveCall = false,
    this.isCurrentCall = false,
  });

  @override
  State<ChatHeader> createState() => _ChatHeaderState();
}

class _ChatHeaderState extends State<ChatHeader> {
  final LayerLink _menuLink = LayerLink();
  OverlayEntry? _menu;

  @override
  void dispose() {
    _closeMenu();
    super.dispose();
  }

  void _closeMenu() {
    _menu?.remove();
    _menu?.dispose();
    _menu = null;
  }

  void _showMenu() {
    if (_menu != null) {
      _closeMenu();
      return;
    }
    _menu = OverlayEntry(
      builder: (overlayContext) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _closeMenu,
            ),
          ),
          CompositedTransformFollower(
            link: _menuLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomRight,
            followerAnchor: Alignment.topRight,
            offset: const Offset(0, 6),
            child: Align(
              alignment: Alignment.topRight,
              widthFactor: 1,
              heightFactor: 1,
              child: WinterFrostDecorator(
                borderRadius: BorderRadius.circular(16),
                showSnowCap: true,
                showFrost: true,
                snowCapHeight: 6.5,
                snowCapInset: 10.0,
                frostIntensity: 0.9,
                child: Container(
                  width: 220,
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.white.withValues(alpha: 0.12),
                    ),
                    boxShadow: const [
                      BoxShadow(color: Color(0x66000000), blurRadius: 18),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.onVideoCallTap != null)
                        _menuAction(
                          CupertinoIcons.videocam_fill,
                          'Видеозвонок',
                          widget.hasActiveCall && !widget.isCurrentCall
                              ? null
                              : widget.onVideoCallTap,
                        ),
                      _menuAction(
                        CupertinoIcons.search,
                        'Поиск',
                        widget.onSearchTap,
                      ),
                      _menuAction(
                        CupertinoIcons.pin_fill,
                        'Закреплённые сообщения',
                        widget.onPinnedTap,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    Overlay.of(context).insert(_menu!);
  }

  Widget _menuAction(IconData icon, String label, VoidCallback? onTap) =>
      CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        onPressed: onTap == null
            ? null
            : () {
                _closeMenu();
                onTap();
              },
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: AppText.mediumTextStyle.copyWith(color: AppColors.white),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final chat = widget.chat;
    String title = widget.isReconnect ? "Соединение..." : chat.name;
    final isOffline = chat.user?.status == UserStatus.offline;
    final bool shouldShowLastVisit = chat.isPersonalChat && isOffline;

    final String lastVisitText = shouldShowLastVisit
        ? UtilText.formatLastVisit(
            chat.user?.lastVisit,
            chat.user?.followLastVisit ?? false,
          )
        : '';
    final typingText = widget.typingNames.isEmpty || widget.isReconnect
        ? ''
        : widget.typingNames.length == 1
        ? '${widget.typingNames.first} печатает...'
        : '${widget.typingNames.take(2).join(', ')}${widget.typingNames.length > 2 ? ' и ещё ${widget.typingNames.length - 2}' : ''} печатают...';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        _kFloatingPanelMargin,
        _kFloatingPanelMargin,
        _kFloatingPanelMargin,
        0,
      ),
      child: Row(
        spacing: 4,
        children: [
          GlassIconButton(
            icon: CupertinoIcons.back,
            onTap: () => Navigator.of(context).pop(),
            size: 36,
          ),

          Expanded(
            child: GestureDetector(
              onTap: widget.onTap,
              behavior: HitTestBehavior.opaque,
              child: WinterFrostDecorator(
                borderRadius: BorderRadius.circular(32),
                showSnowCap: true,
                showFrost: true,
                snowCapHeight: 6.5,
                snowCapInset: 18,
                frostIntensity: 0.85,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: AppColors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8.0,
                      vertical: 3.0,
                    ),
                    child: Row(
                      children: [
                        if (chat.type == ChatType.channel)
                          Container(
                            width: 26,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.actionGrey,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              CupertinoIcons.number,
                              size: 18,
                              color: AppColors.white,
                            ),
                          )
                        else
                          BuildAvatar(
                            url: chat.urlAvatar,
                            decorationUrl: chat.isPersonalChat
                                ? chat.user?.avatarDecorationUrl
                                : null,
                            chatType: chat.type,
                            wh: 26,
                            size: 20,
                            status: chat.isService ? null : chat.user?.status,
                            statusSize: 6,
                            isBookmark: chat.isSoloChat ?? false,
                          ),
                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text.rich(
                                      TextSpan(
                                        children: EmojiTextParser.parse(
                                          title,
                                          emojiSize: 18,
                                          animateEmoji: false,
                                        ),
                                      ),
                                      style: AppText.mediumTextStyle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (chat.isService) ...[
                                    const SizedBox(width: 4),
                                    const ServiceVerifiedBadge(),
                                  ],
                                ],
                              ),
                              if (typingText.isNotEmpty ||
                                  (shouldShowLastVisit &&
                                      lastVisitText.isNotEmpty)) ...[
                                const SizedBox(height: 2),
                                Text(
                                  typingText.isNotEmpty
                                      ? typingText
                                      : lastVisitText,
                                  style: AppText.lowTextStyle.copyWith(
                                    color: AppColors.grey,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ),
            ),
          ),

          if (chat.isSoloChat == false && !chat.isService) ...[
            GlassIconButton(
              icon: widget.isCurrentCall
                  ? CupertinoIcons.arrow_up_left_arrow_down_right
                  : CupertinoIcons.phone_fill,
              onTap: widget.hasActiveCall && !widget.isCurrentCall
                  ? null
                  : widget.onCallTap,
              size: 36,
            ),
          ],
          CompositedTransformTarget(
            link: _menuLink,
            child: GlassIconButton(
              icon: CupertinoIcons.ellipsis_vertical,
              onTap: _showMenu,
              size: 36,
            ),
          ),
        ],
      ),
    );
  }
}
