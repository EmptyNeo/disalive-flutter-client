// presentation/features/profile/direct_profile_screen.dart
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/media_filter_item.dart';
import 'package:disalive/presentation/features/bots/add_bot_to_server_screen.dart';
import 'package:disalive/presentation/features/chat/bloc/chat_bloc.dart';
import 'package:disalive/presentation/features/profile/widgets/direct_profile_content.dart';
import 'package:disalive/presentation/features/profile/widgets/media_stats_section.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class DirectProfileScreen extends StatefulWidget {
  final Chat chat;
  final ValueChanged<MediaStatsCategory>? onMediaCategoryTap;
  final ValueChanged<MediaFilterMutualGroup>? onGroupTap;
  final ValueChanged<MediaFilterMutualServer>? onServerTap;
  final ValueChanged<int>? onMessageTap;

  const DirectProfileScreen({
    super.key,
    required this.chat,
    this.onMediaCategoryTap,
    this.onGroupTap,
    this.onServerTap,
    this.onMessageTap,
  });

  @override
  State<StatefulWidget> createState() => DirectProfileScreenState();
}

class DirectProfileScreenState extends State<DirectProfileScreen> {
  late Chat _chat;

  @override
  void initState() {
    _chat = widget.chat;
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ChatBloc, ChatState>(
      listener: (context, state) {
        if (state is ChatLoaded) {
          final updatedChat = state.chats.firstWhere(
            (c) => c.id == _chat.id,
            orElse: () => _chat,
          );

          if (updatedChat != _chat) {
            setState(() {
              _chat = updatedChat;
            });
          }
        }
      },
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoColors.transparent,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: AppColors.mainBackground,
                border: Border.all(color: AppColors.divider, width: 1),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: _chat.user == null
                    ? Center(
                        child: Text(
                          'Не удалось загрузить профиль',
                          style: TextStyle(
                            color: AppColors.greyple,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      )
                    : Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // 🎯 Используем вынесенный виджет
                          DirectProfileContent(
                            user: _chat.user!,
                            isSoloChat: widget.chat.isSoloChat ?? false,
                            chatId: _chat.id,
                            actions:
                                !_chat.user!.isDeleted &&
                                    _chat.user!.isBot &&
                                    _chat.user!.username?.isNotEmpty == true
                                ? CupertinoButton(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    color: AppColors.blurple,
                                    borderRadius: BorderRadius.circular(12),
                                    onPressed: () => AddBotToServerScreen.open(
                                      context,
                                      botUsername: _chat.user!.username!,
                                      botName: _chat.user!.getDisplayName,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.max,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          CupertinoIcons.plus_app,
                                          size: 18,
                                          color: AppColors.white,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Добавить приложение',
                                          style: AppText.mediumTextStyle
                                              .copyWith(color: AppColors.white),
                                        ),
                                      ],
                                    ),
                                  )
                                : null,
                            onMediaCategoryTap: widget.onMediaCategoryTap,
                            onGroupTap: widget.onGroupTap,
                            onServerTap: widget.onServerTap,
                            onMessageTap: widget.onMessageTap,
                          ),
                          const CustomBackButton(),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
