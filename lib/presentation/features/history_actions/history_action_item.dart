import 'package:disalive/presentation/features/message/widgets/message_link_text.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/entity_action_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/models/history_action.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/presentation/features/profile/user_profile_screen.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/utils/ui/util_date.dart';
import 'package:flutter/cupertino.dart';

class HistoryActionItem extends StatelessWidget {
  const HistoryActionItem({super.key, required this.action, this.onMessageTap});

  final HistoryAction action;
  final ValueChanged<int>? onMessageTap;

  @override
  Widget build(BuildContext context) {
    final type = action.entityActionType;
    final isChat = action.entityType == EntityType.chat;
    final icon = switch (type) {
      EntityActionType.called => CupertinoIcons.phone_fill,
      EntityActionType.joined ||
      EntityActionType.added => CupertinoIcons.person_add_solid,
      EntityActionType.pinned => CupertinoIcons.pin_fill,
      _ => CupertinoIcons.person_crop_circle_badge_minus,
    };
    final color = type == EntityActionType.called
        ? AppColors.green
        : type == EntityActionType.joined || type == EntityActionType.added
        ? AppColors.blurple
        : AppColors.greyple;
    final localTime = action.startTimestamp != null
        ? DateTime.fromMillisecondsSinceEpoch(action.startTimestamp! * 1000)
        : UtilDate.parseDateTime(action.startDate);
    final time = localTime == null
        ? (action.startTimeFormatted ?? '')
        : '${localTime.hour.toString().padLeft(2, '0')}:${localTime.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.actionGrey,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        _userSpan(context, action.initiatorUser, action.userId),
                        TextSpan(
                          text: switch (type) {
                            EntityActionType.called => ' начал звонок',
                            EntityActionType.joined =>
                              isChat
                                  ? ' присоединился к группе'
                                  : ' присоединился к серверу',
                            EntityActionType.cameout =>
                              isChat ? ' вышел из группы' : ' вышел с сервера',
                            EntityActionType.lefted => ' выгнал ',
                            EntityActionType.excluded => ' исключил ',
                            EntityActionType.added => ' добавил ',
                            EntityActionType.pinned => ' закрепил(а) сообщение',
                            null => ' выполнил действие',
                          },
                        ),
                        if (type == EntityActionType.called &&
                            action.durationFormatted != null)
                          TextSpan(
                            text:
                                ', который продлился ${action.durationFormatted}',
                          ),
                        if (type == EntityActionType.lefted ||
                            type == EntityActionType.excluded ||
                            type == EntityActionType.added) ...[
                          _userSpan(
                            context,
                            action.interactionUser,
                            action.interactionUserId,
                          ),
                          TextSpan(
                            text: type == EntityActionType.added
                                ? (isChat ? ' в группу' : ' на сервер')
                                : (isChat ? ' из группы' : ' с сервера'),
                          ),
                        ],
                      ],
                    ),
                    style: AppText.lowTextStyle.copyWith(
                      color: AppColors.greyple,
                    ),
                  ),
                  if (type == EntityActionType.pinned &&
                      action.relatedMessageId != null)
                    CupertinoButton(
                      padding: const EdgeInsets.only(top: 4),
                      minimumSize: Size.zero,
                      onPressed: onMessageTap == null
                          ? null
                          : () => onMessageTap!(action.relatedMessageId!),
                      child: MessageLinkText(
                        text: action.messagePreview?.isNotEmpty == true
                            ? action.messagePreview!
                            : 'Перейти к сообщению',
                        preview: true,
                        emojiSize: 15,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.lowTextStyle.copyWith(
                          color: AppColors.blurple,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (time.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                time,
                style: AppText.lowTextStyle.copyWith(color: AppColors.greyple),
              ),
            ],
          ],
        ),
      ),
    );
  }

  InlineSpan _userSpan(BuildContext context, UserModel? user, int? id) {
    final username = user?.username;
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: GestureDetector(
        onTap: username == null || username.isEmpty
            ? null
            : () => UserProfileScreen.open(context, username: username),
        child: Text.rich(
          TextSpan(
            children: EmojiTextParser.parse(
              user?.displayName ??
                  (id == null ? 'Пользователь' : 'Пользователь $id'),
              emojiSize: 15,
            ),
          ),
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w600,
            fontFamily: user?.fontUsername,
          ),
        ),
      ),
    );
  }
}
