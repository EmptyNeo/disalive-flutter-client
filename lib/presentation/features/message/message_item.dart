// lib/presentation/features/message/message_item.dart
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/enums/ui/message_tail_direction.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/message_additional_data.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/reaction_message.dart';
import 'package:disalive/domain/models/sticker_content.dart';
import 'package:disalive/presentation/features/message/widgets/answer_preview.dart';
import 'package:disalive/presentation/features/message/widgets/invite_message_card.dart';
import 'package:disalive/presentation/features/message/widgets/invite_message_meta.dart';
import 'package:disalive/presentation/features/message/widgets/link_preview.dart';
import 'package:disalive/presentation/features/message/widgets/message_link_text.dart';
import 'package:disalive/presentation/features/message/widgets/message_inline_keyboard.dart';
import 'package:disalive/presentation/features/message/bloc/message_bloc.dart';
import 'package:disalive/presentation/features/message/widgets/media/medias_grid.dart';
import 'package:disalive/presentation/features/message/widgets/message_status_row.dart';
import 'package:disalive/presentation/features/message/widgets/sticker_pack_message_card.dart';
import 'package:disalive/presentation/features/stickers/sticker_pack_link.dart';
import 'package:disalive/presentation/features/profile/user_profile_screen.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_colored_text.dart';
import 'package:disalive/presentation/features/reactions/reactions_grid.dart';
import 'package:disalive/presentation/utils/ui/util_date.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/guild_tag_chip.dart';
import 'package:flutter/cupertino.dart';
import 'package:disalive/presentation/features/polls/poll_message.dart';
import 'package:disalive/domain/services/determining_context_service.dart';

class MessageItem extends StatelessWidget {
  final Message message;
  final bool isMine;
  final bool isRead;
  final bool showSender;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final bool showTime;
  final MessageTailDirection tailDirection;
  final bool showAvatar;
  final bool hasMessageAbove;
  final Color? backgroundMessage;
  final ActionType? isLoading;
  final bool hasError;
  final bool isHighlighted;
  final Function(StickerContent sticker) onStickerTap;

  final void Function(int? messageId)? onNavigateToMessage;
  final void Function(int attachmentIndex)? onTapImage;
  final void Function(Message message, ReactionMessage reaction)? onTapReaction;
  final ValueChanged<String>? onInviteMention;
  final ValueChanged<int>? onChannelTap;
  final EntityKey? roleEntityKey;
  final MessageBloc? messageBloc;

  bool get hasLoading => isLoading != null;

  const MessageItem({
    super.key,
    required this.message,
    required this.isMine,
    required this.isRead,
    this.showSender = false,
    this.onLongPress,
    this.onTap,
    this.onDoubleTap,
    this.showTime = true,
    this.tailDirection = MessageTailDirection.none,
    this.showAvatar = true,
    this.hasMessageAbove = false,
    this.backgroundMessage,
    this.isLoading,
    this.hasError = false,
    this.isHighlighted = false,
    this.onTapImage,
    this.onNavigateToMessage,
    this.onTapReaction,
    this.onInviteMention,
    this.onChannelTap,
    this.roleEntityKey,
    this.messageBloc,
    required this.onStickerTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasForward = message.forwardMessage != null;
    final Message contentMessage = hasForward
        ? message.forwardMessage!
        : message;

    final hasInviteData = contentMessage.inviteData != null;
    final inviteCode = inviteCodeFromText(contentMessage.text);
    final hasInviteCard = hasInviteData && inviteCode != null;
    final stickerPackLink =
        stickerPackLinkFromText(contentMessage.text) ??
        stickerPackLinkFromText(contentMessage.linkPreview?.url);
    final hasStickerPackCard = stickerPackLink != null;
    final displayText = contentMessage.text ?? '';
    final forwardedCaption = hasForward ? message.text?.trim() ?? '' : '';
    final hasLinkPreview =
        contentMessage.linkPreview != null &&
        !hasInviteData &&
        !hasStickerPackCard;
    final hasReactions = message.reactions?.isNotEmpty ?? false;
    final hasAnswer = message.answerMessage != null;
    final showSenderInfo = !isMine && showSender && showAvatar;
    final showStatusRow = isMine || showTime || hasLoading || hasError;
    final poll = contentMessage.additionalData?.poll;
    final hasText = displayText.isNotEmpty && poll == null;
    final List<BotInlineKeyboardRow> keyboardRows =
        message.user?.isBot == true &&
            message.id != null &&
            message.chatId != null
        ? message.additionalData?.inlineKeyboard ?? const []
        : const [];
    final hasKeyboard = keyboardRows.isNotEmpty && messageBloc != null;

    final isMediasOnly =
        MediasGrid.hasOnlyImage(contentMessage) &&
        !hasText &&
        !hasLinkPreview &&
        !hasInviteData &&
        !hasStickerPackCard &&
        !hasReactions &&
        !hasAnswer &&
        !hasForward &&
        !hasKeyboard;

    final bool useInlineStatus =
        showStatusRow &&
        !hasForward &&
        hasText &&
        !hasLinkPreview &&
        !hasInviteData &&
        !hasStickerPackCard &&
        !hasKeyboard &&
        !MediasGrid.hasOnlyImage(contentMessage);

    var backgroundColor = isMine ? AppColors.accent : AppColors.actionGrey;

    if (isMediasOnly) {
      backgroundColor = CupertinoColors.transparent;
    } else if (backgroundMessage != null) {
      backgroundColor = backgroundMessage as Color;
    }

    if (isHighlighted) {
      backgroundColor = AppColors.highlight;
    }

    final paddingLeftBubble = isMine ? 12.0 : 0.0;
    final paddingRightBubble = isMine ? 0.0 : 12.0;

    final paddingBubble = isMediasOnly
        ? EdgeInsets.only(
            left: paddingLeftBubble,
            right: paddingRightBubble,
            top: 0,
            bottom: 0,
          )
        : const EdgeInsets.symmetric(horizontal: 12, vertical: 8);

    return GestureDetector(
      onLongPress: onLongPress,
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Row(
          mainAxisAlignment: isMine
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: showSenderInfo
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (showSenderInfo) ...[
              GestureDetector(
                onTap: () {
                  UserProfileScreen.open(
                    context,
                    username: message.user?.username ?? '',
                  );
                },
                child: BuildAvatar(
                  url: message.user?.pathImage,
                  decorationUrl: message.user?.avatarDecorationUrl,
                  wh: 26,
                  size: 16,
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (!isMine && showSender && !showAvatar) ...[
              const SizedBox(width: 26 + 6),
            ],
            Flexible(
              child: AnimatedContainer(
                key: ValueKey('highlight_anim_${message.id}'),
                duration: const Duration(milliseconds: 1500),
                curve: Curves.linear,
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.75,
                  minWidth: 50,
                ),
                padding: paddingBubble,
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: _buildBorderRadius(),
                ),
                child: Column(
                  crossAxisAlignment: isMine
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showSenderInfo && message.user != null) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: RoleColoredText(
                              text: message.user!.displayName ?? 'Пользователь',
                              role: message.user!.role,
                              style: AppText.lowTextStyle.copyWith(
                                color: AppColors.blurple,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (message.user!.serverTag != null) ...[
                            const SizedBox(width: 5),
                            GuildTagChip(
                              tag: message.user!.serverTag!,
                              compact: true,
                            ),
                          ],
                          if (message.user!.isBot) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.blurple,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'БОТ',
                                style: TextStyle(
                                  color: CupertinoColors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                    ],

                    if (hasForward) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min, // 🎯 Добавляем это
                        children: [
                          BuildAvatar(
                            url: message.forwardMessage?.user?.pathImage,
                            decorationUrl:
                                message.forwardMessage?.user?.avatarDecorationUrl,
                            wh: 16,
                            size: 10,
                          ),
                          const SizedBox(width: 4),
                          // 🎯 УБИРАЕМ Flexible отсюда! Текст сам обрежется из-за maxLines: 1,
                          // а Row не будет растягиваться на всю ширину пузыря.
                          Text(
                            'Переслано от ${message.forwardMessage?.user?.getDisplayName}',
                            style: AppText.lowTextStyle.copyWith(
                              color: isMine
                                  ? AppColors.onBlurple.withValues(alpha: 0.85)
                                  : AppColors.linkBlue,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],

                    if (hasAnswer)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onNavigateToMessage?.call(
                          message.answerMessage?.id,
                        ),
                        child: AnswerPreview(
                          message: message.answerMessage,
                          isMine: isMine,
                        ),
                      ),

                    if (poll != null &&
                        contentMessage.id != null &&
                        contentMessage.chatId != null)
                      PollMessage(
                        poll: poll,
                        isMine: isMine,
                        messageId: contentMessage.id!,
                        chatId: contentMessage.chatId!,
                        entity:
                            roleEntityKey ??
                            DeterminingContextService.getEntityKey(),
                        readOnly: hasForward,
                      ),

                    if (hasText && useInlineStatus)
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          MessageLinkText(
                            text: displayText,
                            onChannelTap: onChannelTap,
                            roleEntityKey: roleEntityKey,
                            style: AppText.mediumTextStyle.copyWith(
                              color: isMine
                                  ? AppColors.onBlurple
                                  : AppColors.white,
                            ),
                            reserveWidth: _statusReserveWidth(),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: MessageStatusRow(
                              message: message,
                              isMine: isMine,
                              isRead: isRead,
                              showTime: showTime,
                              isLoading: isLoading,
                              hasError: hasError,
                            ),
                          ),
                        ],
                      )
                    else if (hasText)
                      MessageLinkText(
                        text: displayText,
                        onChannelTap: onChannelTap,
                        roleEntityKey: roleEntityKey,
                        style: AppText.mediumTextStyle.copyWith(
                          color: isMine ? AppColors.onBlurple : AppColors.white,
                        ),
                      ),

                    if (hasLinkPreview)
                      LinkPreview(
                        link: contentMessage.linkPreview!,
                        isMine: isMine,
                      ),
                    if (hasInviteCard)
                      InviteMessageCard(
                        invite: contentMessage.inviteData!,
                        code: inviteCode,
                        onMention: onInviteMention,
                      ),
                    if (hasStickerPackCard)
                      StickerPackMessageCard(
                        packId: stickerPackLink.packId,
                        onStickerTap: onStickerTap,
                      ),

                    MediasGrid(
                      message: contentMessage,
                      isMine: isMine,
                      hasContentAbove:
                          hasText ||
                          hasAnswer ||
                          hasForward ||
                          hasStickerPackCard,
                      onStickerTap: onStickerTap,
                      onTapImage: onTapImage,
                      showTime: showTime,
                      isRead: isRead,
                      isLoading: isLoading,
                      hasError: hasError,
                    ),

                    if (forwardedCaption.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      MessageLinkText(
                        text: forwardedCaption,
                        onChannelTap: onChannelTap,
                        roleEntityKey: roleEntityKey,
                        style: AppText.mediumTextStyle.copyWith(
                          color: isMine ? AppColors.onBlurple : AppColors.white,
                        ),
                      ),
                    ],

                    if (hasKeyboard) ...[
                      const SizedBox(height: 7),
                      MessageInlineKeyboard(
                        messageId: message.id!,
                        chatId: message.chatId!,
                        rows: keyboardRows,
                        messageBloc: messageBloc!,
                      ),
                    ],

                    if (hasReactions) ...[
                      const SizedBox(height: 4),
                      ReactionsGrid(
                        reactions: message.reactions!,
                        message: message,
                        isMine: isMine,
                        onTapReaction: onTapReaction,
                      ),
                    ],

                    // 🎯 Используем новый виджет и здесь, если статус не inline
                    if (showStatusRow &&
                        !useInlineStatus &&
                        !MediasGrid.hasOnlyImage(contentMessage)) ...[
                      const SizedBox(height: 2),
                      Align(
                        alignment: Alignment.centerRight,
                        child: MessageStatusRow(
                          message: message,
                          isMine: isMine,
                          isRead: isRead,
                          showTime: showTime,
                          isLoading: isLoading,
                          hasError: hasError,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData getLoadingIcon() {
    switch (isLoading) {
      case null:
      case ActionType.create:
      case ActionType.update:
        return CupertinoIcons.time;
      case ActionType.delete:
        return CupertinoIcons.trash;
      case ActionType.block:
        return CupertinoIcons.lock_fill;
    }
  }

  BorderRadius _buildBorderRadius() {
    final Radius small = const Radius.circular(4); // Обычный хвостик
    final Radius big = const Radius.circular(14); // Скругленный угол
    final Radius square = const Radius.circular(8); // Плоский стык
    final Radius pronounced =
        Radius.zero; // Острый хвостик, тянущийся к аватару

    // Проверяем, что это чужое сообщение именно в групповом чате
    final bool isOtherInGroup = !isMine && showSender;

    if (isOtherInGroup) {
      // --- ЛОГИКА ДЛЯ ГРУППОВЫХ ЧАТОВ (Telegram-стиль) ---
      if (tailDirection == MessageTailDirection.none) {
        // Среднее сообщение: левая сторона плоская, правая круглая
        return BorderRadius.only(
          topLeft: square,
          bottomLeft: square,
          topRight: big,
          bottomRight: big,
        );
      } else {
        // tailDirection == MessageTailDirection.down (Первое, Последнее или Единственное)
        return BorderRadius.only(
          topRight: big,
          bottomRight: big,
          // Если есть сообщение выше (Последнее) — делаем стык. Иначе (Первое/Единственное) — круглый верх без стыков
          topLeft: hasMessageAbove ? square : big,
          // Если есть аватар (Последнее/Единственное) — тянем острый хвост к нему. Иначе (Первое) — обычный хвост вниз
          bottomLeft: showAvatar ? pronounced : small,
        );
      }
    } else {
      // --- СТРОГАЯ ЛОГИКА ДЛЯ МОИХ (isMine) И ЛИЧНЫХ ЧАТОВ ---
      if (tailDirection == MessageTailDirection.none) {
        return BorderRadius.only(
          topLeft: isMine ? big : square,
          bottomLeft: isMine ? big : square,
          topRight: isMine ? square : big,
          bottomRight: isMine ? square : big,
        );
      }

      if (isMine) {
        if (tailDirection == MessageTailDirection.up) {
          return BorderRadius.only(
            topLeft: big,
            bottomLeft: big,
            topRight: small,
            bottomRight: big,
          );
        } else {
          return BorderRadius.only(
            topLeft: big,
            bottomLeft: big,
            topRight: hasMessageAbove ? square : big,
            bottomRight: small,
          );
        }
      } else {
        if (tailDirection == MessageTailDirection.up) {
          return BorderRadius.only(
            topRight: big,
            bottomRight: big,
            topLeft: small,
            bottomLeft: big,
          );
        } else {
          return BorderRadius.only(
            topRight: big,
            bottomRight: big,
            topLeft: hasMessageAbove ? square : big,
            bottomLeft: small,
          );
        }
      }
    }
  }

  // Сколько горизонтального места "вырезать" в конце текста под время и
  // галочки, чтобы Positioned-статус в Stack не наезжал на буквы.
  //
  // Раньше ширина строки времени была захардкожена ("28"), а не измерена —
  // из-за этого резерв то не совпадал с реальным виджетом (текст с временем
  // слипались), то оказывался чуть больше (пустое место справа от статуса).
  // Теперь ширину "чч:мм" меряем тем же TextPainter'ом и тем же стилем,
  // которым он реально рисуется в _buildStatusRow(), так что резерв всегда
  // равен фактическому размеру виджета — плюс явный отступ (_kStatusGap)
  // между текстом и статусом, как в Telegram.
  static const double _kStatusGap = 6;

  double _statusReserveWidth() {
    double width = _kStatusGap;
    if (hasLoading || hasError) {
      width += 11 + 4; // иконка + отступ
    }
    if (showTime) {
      final timeStyle = AppText.lowTextStyle.copyWith(fontSize: 10);
      width += _measureTextWidth(UtilDate.formatTime(message.time), timeStyle);
      if (isMine) width += 4;
    }
    if (isMine) {
      width += isRead ? 18 : 12; // двойная/одинарная галочка
    }
    return width;
  }

  double _measureTextWidth(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.width;
  }
}
