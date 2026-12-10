import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/data/repositories/local_chat_state_repository.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/enums/chat_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/domain/enums/appeal_target_type.dart';
import 'package:disalive/presentation/features/appeals/blocked_entity_notice.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/presentation/features/chat/chat_screen.dart';
import 'package:disalive/presentation/utils/ui/pluralize.dart';
import 'package:disalive/presentation/features/message/widgets/message_link_text.dart';
import 'package:disalive/presentation/utils/ui/util_date.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/service_verified_badge.dart';
import 'package:flutter/cupertino.dart';

class ChatItem extends StatefulWidget {
  final Chat chat;
  final VoidCallback? onLongPress;
  final bool isReconnect;

  const ChatItem({
    super.key,
    required this.chat,
    required this.isReconnect,
    required this.onLongPress,
  });

  @override
  State<ChatItem> createState() => _ChatItemState();
}

class _ChatItemState extends State<ChatItem> {
  bool _pressed = false;
  late final LocalChatStateRepository _localState;

  @override
  void initState() {
    super.initState();
    _localState = sl<LocalChatStateRepository>();
    _localState.revision.addListener(_onDraftChanged);
  }

  void _onDraftChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _localState.revision.removeListener(_onDraftChanged);
    super.dispose();
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final chat = widget.chat;
    final bool isPinned = chat.member?.isFixed ?? false;
    final bool isMuted = chat.member?.isMuted ?? false;
    final int unreadCount = chat.unreadCount;
    final bool hasUnread = chat.hasUnreadMessages;
    final String? time = UtilDate.formatDayTime(chat.lastMessageTime, false);
    final currentUserId = sl<UserRepository>().getCurrentUser()?.id;
    final draft = _localState.getDraft(currentUserId, chat.id);
    final hasDraft = draft != null && !draft.isEmpty;
    final draftText = draft?.text.trim() ?? '';
    final lastMessageText = chat.lastMessageText?.trim() ?? '';
    final lastMessagePreview =
        currentUserId != null && chat.lastMessageUserId == currentUserId
        ? 'Вы: $lastMessageText'
        : lastMessageText;
    final selectedServerId = sl<ServerRepository>().selectedServerId;
    final EntityKey? roleEntityKey = chat.type == ChatType.channel
        ? selectedServerId == null
              ? null
              : EntityKey(
                  entityId: selectedServerId,
                  entityType: EntityType.server,
                )
        : EntityKey(entityId: chat.id, entityType: EntityType.chat);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (chat.isGroup && chat.isChatBlocked) {
          BlockedEntityNotice.show(
            context,
            type: AppealTargetType.group,
            id: chat.id,
            name: chat.name,
          );
        } else {
          ChatScreen.open(context, chat, widget.isReconnect);
        }
      },
      onTapDown: (_) => _setPressed(true),
      onTapCancel: () => _setPressed(false),
      onTapUp: (_) => _setPressed(false),
      onLongPress: widget.onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: _pressed
              ? AppColors.white.withValues(alpha: 0.06)
              : CupertinoColors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            BuildAvatar(
              url: chat.urlAvatar,
              decorationUrl: chat.isPersonalChat
                  ? chat.user?.avatarDecorationUrl
                  : null,
              chatType: chat.type,
              isBookmark: chat.isSoloChat ?? false,
              isGroup: chat.isGroup,
              wh: 32,
              size: 22,
              status: chat.isPersonalChat ? chat.user?.status : null,
            ),
            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Верхняя строка: имя слева (гибкое), время справа
                  // (фиксированное, короткое — больше не съедает всё место).
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  chat.name,
                                  style: TextStyle(
                                    color: AppColors.white,
                                    fontSize: 14,
                                    fontWeight: hasUnread
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (chat.isService) ...[
                                const SizedBox(width: 4),
                                const ServiceVerifiedBadge(size: 14),
                              ],
                              if (chat.isPersonalChat &&
                                  chat.user?.isBannedUser == true) ...[
                                const SizedBox(width: 4),
                                Semantics(
                                  label: 'Пользователь заблокирован',
                                  child: Icon(
                                    CupertinoIcons.exclamationmark_shield,
                                    color: AppColors.errorRed,
                                    size: 14,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (chat.isAnyBlocked) ...[
                        const SizedBox(width: 4),
                        Icon(
                          CupertinoIcons.lock_fill,
                          color: AppColors.iconGrey,
                          size: 13,
                        ),
                      ],
                      if (isMuted) ...[
                        const SizedBox(width: 4),
                        Icon(
                          CupertinoIcons.speaker_slash_fill,
                          color: AppColors.iconGrey,
                          size: 13,
                        ),
                      ],
                      if (time != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          time,
                          style: TextStyle(
                            color: hasUnread
                                ? AppColors.blurple
                                : AppColors.iconGrey,
                            fontSize: 12,
                            fontWeight: hasUnread
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),

                  // Нижняя строка: черновик или последнее сообщение, затем
                  // количество участников, если сообщений ещё нет.
                  Row(
                    children: [
                      Expanded(
                        child: hasDraft
                            ? MessageLinkText(
                                text: draftText.isEmpty
                                    ? 'Черновик:'
                                    : 'Черновик: $draftText',
                                roleEntityKey: roleEntityKey,
                                preview: true,
                                emojiSize: 14,
                                style: const TextStyle(
                                  color: AppColors.red,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : lastMessageText.isNotEmpty
                            ? MessageLinkText(
                                text: lastMessagePreview,
                                roleEntityKey: roleEntityKey,
                                preview: true,
                                emojiSize: 14,
                                style: TextStyle(
                                  color: AppColors.greyple,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : (chat.isGroup && chat.memberCount != null)
                            ? Text(
                                Pluralize.members(chat.memberCount!),
                                style: TextStyle(
                                  color: AppColors.greyple,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : const SizedBox.shrink(),
                      ),
                      if (isPinned) ...[
                        Icon(
                          CupertinoIcons.pin_fill,
                          color: AppColors.iconGrey,
                          size: 13,
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (hasUnread)
                        Container(
                          constraints: const BoxConstraints(minWidth: 20),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            // Если чат в муте, бейдж серый, иначе акцентный
                            color: isMuted
                                ? AppColors.mainGrey
                                : AppColors.blurple,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            unreadCount > 99 ? '99+' : unreadCount.toString(),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.onBlurple,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
