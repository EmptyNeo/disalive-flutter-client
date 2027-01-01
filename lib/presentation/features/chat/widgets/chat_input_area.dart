import 'package:disalive/presentation/features/chat/widgets/message_formatting_menu.dart';
import 'package:disalive/presentation/widgets/message_editing_controller.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';

import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/bot_chat_commands.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/channel_server.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/emojis/emoji_definition.dart';
import 'package:disalive/domain/repositories/server_emoji_pack_repository.dart';
import 'package:disalive/domain/services/emojis_handler.dart';
import 'package:disalive/domain/models/ui/chat_attachment.dart';
import 'package:disalive/domain/models/upload_file.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/repositories/channel_server_repository.dart';
import 'package:disalive/domain/repositories/members_repository.dart';
import 'package:disalive/domain/repositories/role_member_repository.dart';
import 'package:disalive/domain/services/determining_context_service.dart';
import 'package:disalive/presentation/features/bots/bloc/bot_chat_bloc.dart';
import 'package:disalive/presentation/features/chat/channel_mention.dart';
import 'package:disalive/presentation/features/chat/role_mention.dart';
import 'package:disalive/presentation/features/chat/user_mention.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_colored_text.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_emoji.dart';
import 'package:disalive/presentation/features/message/bloc/message_bloc.dart';
import 'package:disalive/presentation/utils/app_clipboard.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/features/chat/widgets/attachments/attachment_container.dart';
import 'package:disalive/presentation/features/chat/widgets/banners/input_banner_top.dart';
import 'package:disalive/presentation/features/chat/widgets/bot_commands_popover.dart';
import 'package:disalive/presentation/features/chat/widgets/bot_reply_keyboard.dart';
import 'package:disalive/presentation/features/chat/widgets/voice/voice_record_overlay.dart';
import 'package:disalive/presentation/widgets/buttons/glass_icon_button.dart';
import 'package:disalive/presentation/widgets/emoji_text_editing_controller.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/emoji_widget.dart';
import 'package:disalive/presentation/widgets/modals/confirmation_modal.dart';
import 'package:disalive/presentation/widgets/winter/winter_frost_decorator.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

const double _kFloatingPanelMargin = 8;

class ChatInputArea extends StatefulWidget {
  final Chat chat;
  final ChannelServer? channel;
  final int? serverId;
  final bool isReconnect;
  final bool canSendMessages;
  final bool isModerationMuted;
  final int? currentUserId;
  final bool canManageMessages;
  final FocusNode inputFocusNode;
  final GlobalKey inputKey;
  final bool hasEdit;
  final bool hasAnswer;
  final Message? answerMessage;
  final ValueNotifier<bool> hasNeedSend;
  final TextEditingController textController;
  final VoidCallback cancelBanner;
  final Function(Message message) onSendMessage;
  final Function(Message message) onApplyEdit;
  final List<ChatAttachment> attachments;
  final VoidCallback onPickAttachment;
  final Function(ChatAttachment) onRemoveAttachment;
  final Function(ChatAttachment) onUpdateAttachment;
  final Function(UploadFile file, double durationSeconds) onSendVoiceMessage;
  final Function() onToggleExtraPanel;
  final Function() onHideKeyboard;
  final bool isExtraPanelOpen;
  final BotChatState? botChatState;
  final VoidCallback? onToggleBotKeyboard;
  final VoidCallback? onHideBotKeyboard;
  final VoidCallback? onBotStart;
  final VoidCallback? onBotStartCancel;

  const ChatInputArea({
    super.key,
    required this.chat,
    this.channel,
    this.serverId,
    required this.isReconnect,
    this.canSendMessages = true,
    this.isModerationMuted = false,
    this.currentUserId,
    this.canManageMessages = false,
    required this.inputKey,
    required this.textController,
    required this.hasEdit,
    required this.hasAnswer,
    required this.answerMessage,
    required this.hasNeedSend,
    required this.cancelBanner,
    required this.onSendMessage,
    required this.onApplyEdit,
    required this.inputFocusNode,
    required this.attachments,
    required this.onPickAttachment,
    required this.onRemoveAttachment,
    required this.onUpdateAttachment,
    required this.onSendVoiceMessage,
    required this.onToggleExtraPanel,
    required this.onHideKeyboard,
    required this.isExtraPanelOpen,
    this.botChatState,
    this.onToggleBotKeyboard,
    this.onHideBotKeyboard,
    this.onBotStart,
    this.onBotStartCancel,
  });

  @override
  State<ChatInputArea> createState() => _ChatInputAreaState();
}

class _ChatInputAreaState extends State<ChatInputArea> {
  // 🎯 Ключ для прямого вызова методов внутри VoiceRecordOverlay
  final GlobalKey<VoiceRecordOverlayState> _voiceRecorderKey = GlobalKey();
  final GlobalKey _micButtonKey = GlobalKey();
  OverlayEntry? _voiceOverlayEntry;
  ChannelMentionQuery? _mentionQuery;
  UserMentionQuery? _userMentionQuery;
  ({int start, int end, String text})? _emojiQuery;
  String? _slashCommandQuery;
  bool _commandMenuOpenManually = false;
  bool _loadingChannels = false;
  List<Member> _mentionMembers = const [];
  List<RoleMember> _mentionRoles = const [];
  EntityKey? _loadedMembersKey;
  EntityKey? _loadedRolesKey;
  Timer? _slowModeTimer;
  DateTime? _slowModeLastSentAt;
  int _slowModeRemaining = 0;

  @override
  void initState() {
    super.initState();
    widget.textController.addListener(_updateMentionQuery);
    _loadEmojiData();
    _loadMentionRoles();
    _syncSlowMode();
  }

  Future<void> _loadEmojiData() async {
    await EmojisHandler.instance.initialize();
    try {
      await EmojisHandler.instance.loadServerEmojiPacks(
        sl<ServerEmojiPackRepository>(),
      );
    } catch (_) {
      // Built-in emojis remain available if server packs cannot be loaded.
    }
    if (mounted) setState(() {});
  }

  ({int start, int end, String text})? _emojiQueryAtCaret() {
    final value = widget.textController.value;
    final selection = value.selection;
    if (!selection.isValid || !selection.isCollapsed) return null;
    final caret = selection.extentOffset;
    if (caret < 2 || caret > value.text.length) return null;
    final beforeCaret = value.text.substring(0, caret);
    final match = RegExp(r':([a-zA-Z0-9_]+)$').firstMatch(beforeCaret);
    if (match == null) return null;
    final start = match.start;
    if (start > 0 &&
        RegExp(r'[a-zA-Z0-9_/:]').hasMatch(value.text[start - 1])) {
      return null;
    }
    return (start: start, end: caret, text: match.group(1)!);
  }

  @override
  void didUpdateWidget(covariant ChatInputArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.textController != widget.textController) {
      oldWidget.textController.removeListener(_updateMentionQuery);
      widget.textController.addListener(_updateMentionQuery);
    }
    if (oldWidget.channel != widget.channel) _syncSlowMode();
    if (oldWidget.serverId != widget.serverId ||
        oldWidget.chat.id != widget.chat.id ||
        oldWidget.canSendMessages != widget.canSendMessages) {
      _loadedMembersKey = null;
      _mentionMembers = const [];
      _loadedRolesKey = null;
      _mentionRoles = const [];
      _updateMentionQuery();
      _loadMentionRoles();
      if (_userMentionQuery != null) {
        _loadMentionMembers();
      }
    }
  }

  DateTime? _parseSlowModeTimestamp(String? value) {
    if (value == null || value.isEmpty) return null;
    final hasTimezone =
        value.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(value);
    return DateTime.tryParse(hasTimezone ? value : '${value}Z')?.toUtc();
  }

  void _syncSlowMode() {
    _slowModeTimer?.cancel();
    _slowModeLastSentAt = _parseSlowModeTimestamp(
      widget.channel?.slowModeLastSentAt,
    );
    _updateSlowModeRemaining();
    if ((widget.channel?.slowModeSeconds ?? 0) > 0) {
      _slowModeTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _updateSlowModeRemaining(),
      );
    }
  }

  void _updateSlowModeRemaining() {
    final seconds = widget.channel?.slowModeSeconds ?? 0;
    final lastSentAt = _slowModeLastSentAt;
    final remaining = seconds <= 0 || lastSentAt == null
        ? 0
        : (seconds - DateTime.now().toUtc().difference(lastSentAt).inSeconds)
              .clamp(0, seconds);
    if (!mounted) {
      _slowModeRemaining = remaining;
      return;
    }
    if (_slowModeRemaining != remaining) {
      setState(() => _slowModeRemaining = remaining);
    }
  }

  String? _slashCommandQueryFromInput() {
    final commands = widget.botChatState?.commands;
    if (commands == null || commands.isEmpty || !widget.canSendMessages) {
      return null;
    }
    final text = widget.textController.text.replaceAll('\u00A0', ' ');
    final match = RegExp(r'^\/([a-zA-Z0-9_]*)$').firstMatch(text);
    return match?.group(1)?.toLowerCase();
  }

  List<BotCommand> _visibleBotCommands(bool isInputAllowed) {
    final commands = widget.botChatState?.commands ?? const <BotCommand>[];
    if (!isInputAllowed || widget.hasEdit || commands.isEmpty) {
      return const [];
    }
    final slashQuery = _slashCommandQuery;
    if (slashQuery != null) {
      if (slashQuery.isEmpty) return commands;
      return commands
          .where(
            (item) =>
                item.command.toLowerCase().contains(slashQuery) ||
                item.description.toLowerCase().contains(slashQuery),
          )
          .toList();
    }
    if (_commandMenuOpenManually) return commands;
    return const [];
  }

  void _selectBotCommand(BotCommand command) {
    widget.textController.clear();
    setState(() {
      _commandMenuOpenManually = false;
      _slashCommandQuery = null;
    });
    widget.onSendMessage(Message(text: '/${command.command}'));
  }

  void _updateMentionQuery() {
    final slashCommandQuery = _slashCommandQueryFromInput();
    final emojiQuery = widget.canSendMessages ? _emojiQueryAtCaret() : null;
    final userQuery = widget.canSendMessages
        ? UserMention.queryAtCaret(widget.textController.value)
        : null;
    final query = widget.serverId == null || !widget.canSendMessages
        ? null
        : ChannelMention.queryAtCaret(widget.textController.value);
    if (query?.start == _mentionQuery?.start &&
        query?.end == _mentionQuery?.end &&
        query?.text == _mentionQuery?.text &&
        userQuery?.start == _userMentionQuery?.start &&
        userQuery?.end == _userMentionQuery?.end &&
        userQuery?.text == _userMentionQuery?.text &&
        emojiQuery?.start == _emojiQuery?.start &&
        emojiQuery?.end == _emojiQuery?.end &&
        emojiQuery?.text == _emojiQuery?.text &&
        slashCommandQuery == _slashCommandQuery) {
      return;
    }
    setState(() {
      _mentionQuery = query;
      _userMentionQuery = userQuery;
      _emojiQuery = emojiQuery;
      _slashCommandQuery = slashCommandQuery;
      if (slashCommandQuery != null) {
        _commandMenuOpenManually = false;
      }
    });
    if (userQuery != null) {
      _loadMentionMembers();
      _loadMentionRoles();
    }
    final serverId = widget.serverId;
    if (query != null &&
        serverId != null &&
        !_loadingChannels &&
        sl<ChannelServerRepository>().getCached(serverId).isEmpty) {
      _loadingChannels = true;
      sl<ChannelServerRepository>().get(serverId).then((_) {
        _loadingChannels = false;
        if (mounted) setState(() {});
      });
    }
  }

  Future<void> _loadMentionMembers() async {
    final entityId = widget.serverId ?? widget.chat.id;
    final key = EntityKey(
      entityId: entityId,
      entityType: widget.serverId == null ? EntityType.chat : EntityType.server,
    );
    if (_loadedMembersKey == key) return;
    _loadedMembersKey = key;
    final repository = sl<MembersRepository>();
    var members = await repository.getCached(key);
    if (members.isEmpty || members.every((member) => member.user == null)) {
      final result = await repository.get(key.entityId, key.entityType);
      result.fold((_) {
        if (_loadedMembersKey == key) _loadedMembersKey = null;
      }, (loaded) => members = loaded);
    }
    if (!mounted || _loadedMembersKey != key) return;
    setState(() => _mentionMembers = members);
  }

  Future<void> _loadMentionRoles() async {
    final key = EntityKey(
      entityId: widget.serverId ?? widget.chat.id,
      entityType: widget.serverId == null ? EntityType.chat : EntityType.server,
    );
    if (_loadedRolesKey == key) return;
    _loadedRolesKey = key;
    final repository = sl<RoleMemberRepository>();
    var roles = repository.getCached(key);
    if (!repository.hasCached(key)) {
      final result = await repository.get(key.entityId, key.entityType);
      result.fold((_) {
        if (_loadedRolesKey == key) _loadedRolesKey = null;
      }, (loaded) => roles = loaded);
    }
    if (!mounted || _loadedRolesKey != key) return;
    if (widget.textController is MessageEditingController) {
      (widget.textController as MessageEditingController).setKnownRoles(roles);
    }
    setState(() => _mentionRoles = roles);
  }

  void _insertUser(Member member) {
    final query = _userMentionQuery;
    final user = member.user;
    if (query == null || user == null) return;
    widget.textController.value = UserMention.insert(
      widget.textController.value,
      query,
      user,
    );
    widget.inputFocusNode.requestFocus();
  }

  void _insertRole(RoleMember role) {
    final query = _userMentionQuery;
    if (query == null) return;
    if (widget.textController is MessageEditingController) {
      (widget.textController as MessageEditingController).insertRole(
        query,
        role,
      );
    } else {
      widget.textController.value = RoleMention.insert(
        widget.textController.value,
        query,
        role,
      );
    }
    widget.inputFocusNode.requestFocus();
  }

  void _insertChannel(ChannelServer channel) {
    final query = _mentionQuery;
    if (query == null) return;
    widget.textController.value = ChannelMention.insert(
      widget.textController.value,
      query,
      channel,
    );
    widget.inputFocusNode.requestFocus();
  }

  void _insertEmojiSuggestion(EmojiDefinition emoji) {
    final query = _emojiQuery;
    if (query == null) return;
    final value = widget.textController.value;
    final suffix = value.text.substring(query.end);
    final token = emoji.token;
    final inserted =
        '$token${suffix.isEmpty || !RegExp(r'\s').hasMatch(suffix[0]) ? ' ' : ''}';
    widget.textController.value = TextEditingValue(
      text: value.text.replaceRange(query.start, query.end, inserted),
      selection: TextSelection.collapsed(offset: query.start + inserted.length),
    );
    widget.inputFocusNode.requestFocus();
  }

  bool get _isRecording => _voiceOverlayEntry != null;

  bool get _hasBanner => widget.hasEdit || widget.hasAnswer;

  @override
  void dispose() {
    _slowModeTimer?.cancel();
    widget.textController.removeListener(_updateMentionQuery);
    _removeVoiceOverlay();
    super.dispose();
  }

  void _showVoiceRecorder() async {
    widget.onHideKeyboard();

    if (_voiceOverlayEntry != null) return;

    _voiceOverlayEntry = OverlayEntry(
      builder: (context) => Stack(
        children: [
          const Positioned.fill(child: AbsorbPointer(absorbing: true)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: VoiceRecordOverlay(
              key: _voiceRecorderKey,
              onSend: (data) {
                _removeVoiceOverlay();
                widget.onSendVoiceMessage(data.file, data.durationSeconds);
              },
              onCancel: _removeVoiceOverlay,
              onLock: (isLocked) {},
            ),
          ),
        ],
      ),
    );

    Overlay.of(context, rootOverlay: true).insert(_voiceOverlayEntry!);

    // 🎯 3. ЖДЁМ, ПОКА ИНТЕРФЕЙС НАЧНЁТ СДВИГАТЬСЯ ПОСЛЕ СКРЫТИЯ КЛАВИАТУРЫ
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Небольшая задержка гарантирует, что RenderBox кнопки уже обновил свои координаты
      Future.delayed(const Duration(milliseconds: 1500), () {
        final micBox =
            _micButtonKey.currentContext?.findRenderObject() as RenderBox?;

        if (micBox != null && _voiceRecorderKey.currentState != null) {
          // Получаем ЦЕНТР кнопки микрофона в новых глобальных координатах
          final centerPosition = micBox.localToGlobal(
            Offset(micBox.size.width / 2, micBox.size.height / 2),
          );

          _voiceRecorderKey.currentState!.startDrag(centerPosition);
        }
      });
    });
  }

  Widget _buildChannelSuggestions(int serverId, ChannelMentionQuery query) {
    final channels = sl<ChannelServerRepository>()
        .getCached(serverId)
        .where(
          (channel) =>
              channel.chatId != null &&
              (channel.chatName ?? '').toLowerCase().contains(
                query.text.toLowerCase(),
              ),
        )
        .take(6)
        .toList();
    if (channels.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      constraints: const BoxConstraints(maxHeight: 224),
      decoration: BoxDecoration(
        color: AppColors.lightGrey,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.08)),
      ),
      child: ListView.builder(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 5),
        itemCount: channels.length,
        itemBuilder: (context, index) {
          final channel = channels[index];
          return CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            onPressed: () => _insertChannel(channel),
            child: Row(
              children: [
                Icon(
                  channel.type == 'voice'
                      ? CupertinoIcons.speaker_2_fill
                      : CupertinoIcons.number,
                  size: 18,
                  color: AppColors.greyple,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: EmojiTextParser.parse(
                        channel.chatName ?? 'Канал',
                        emojiSize: 18,
                        animateEmoji: false,
                      ),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildUserSuggestions(UserMentionQuery query) {
    final normalizedQuery = query.text.toLowerCase();
    final matchedRoles =
        _mentionRoles.where((role) {
          if (role.id == null) return false;
          if (role.isEveryone) {
            return normalizedQuery.isEmpty ||
                'everyone'.contains(normalizedQuery);
          }
          return role.mentionLabel.toLowerCase().contains(normalizedQuery);
        }).toList()..sort((a, b) {
          if (a.isEveryone != b.isEveryone) return a.isEveryone ? -1 : 1;
          return 0;
        });
    final roles = matchedRoles.take(3).toList();
    final members = _mentionMembers
        .where((member) {
          final username = member.user?.username;
          return username != null &&
              username.toLowerCase().contains(normalizedQuery);
        })
        .take(6 - roles.length)
        .toList();
    if (members.isEmpty && roles.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      constraints: const BoxConstraints(maxHeight: 224),
      decoration: BoxDecoration(
        color: AppColors.lightGrey,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.08)),
      ),
      child: ListView.builder(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 5),
        itemCount: roles.length + members.length,
        itemBuilder: (context, index) {
          if (index < roles.length) {
            final role = roles[index];
            return CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              onPressed: () => _insertRole(role),
              child: Row(
                children: [
                  Icon(
                    role.isEveryone
                        ? CupertinoIcons.person_3_fill
                        : CupertinoIcons.person_2_fill,
                    size: 22,
                    color: role.isEveryone
                        ? AppColors.blurple
                        : AppColors.greyple,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RoleColoredText(
                          text: '@${role.mentionLabel}',
                          role: role,
                          style: AppText.mediumTextStyle.copyWith(
                            color: AppColors.white,
                            fontWeight: role.isEveryone
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (role.isEveryone)
                          Text(
                            'Уведомить всех участников сервера',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.lowTextStyle.copyWith(
                              color: AppColors.greyple,
                              fontSize: 11.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!role.isEveryone && role.emoji?.isNotEmpty == true)
                    RoleEmoji(role.emoji, size: 18),
                ],
              ),
            );
          }
          final member = members[index - roles.length];
          final user = member.user!;
          return CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            onPressed: () => _insertUser(member),
            child: Row(
              children: [
                BuildAvatar(
                  url: user.urlAvatar,
                  decorationUrl: user.avatarDecorationUrl,
                  wh: 28,
                  size: 14,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${user.getDisplayName}  @${user.username}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmojiSuggestions(String query) {
    final emojis = EmojisHandler.instance
        .search(query)
        .where(
          (emoji) =>
              emoji.name?.toLowerCase().contains(query.toLowerCase()) == true,
        )
        .take(6)
        .toList();
    if (emojis.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      constraints: const BoxConstraints(maxHeight: 260),
      decoration: BoxDecoration(
        color: AppColors.lightGrey,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 9, 14, 4),
            child: Text(
              'Эмодзи по запросу :$query',
              style: AppText.lowTextStyle.copyWith(color: AppColors.greyple),
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 5),
              itemCount: emojis.length,
              itemBuilder: (context, index) {
                final emoji = emojis[index];
                final sheet = EmojisHandler.instance.getSheetDataByCategory(
                  emoji.categoryName ?? '',
                );
                if (sheet == null) return const SizedBox.shrink();
                return CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 5,
                  ),
                  onPressed: () => _insertEmojiSuggestion(emoji),
                  child: Row(
                    children: [
                      EmojiWidget(emoji: emoji, sheetData: sheet, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          emoji.token,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.mediumTextStyle.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _removeVoiceOverlay() {
    if (_voiceOverlayEntry != null) {
      _voiceOverlayEntry!.remove();
      _voiceOverlayEntry = null;
    }
  }

  BorderRadiusGeometry get _getRadiusForButton => BorderRadius.only(
    topLeft: Radius.circular(_hasBanner ? 12 : 36),
    topRight: Radius.circular(_hasBanner ? 12 : 36),
    bottomLeft: const Radius.circular(36),
    bottomRight: const Radius.circular(36),
  );

  void _copySelected(MessageLoaded state) {
    final contents = state.messages
        .where((message) => state.selectedMessageIds.contains(message.id))
        .toList()
        .reversed
        .map(
          (message) => message.plainText.trim().isNotEmpty
              ? message.plainText.trim()
              : '[Вложение]',
        )
        .join('\n');
    if (contents.isEmpty) return;
    AppClipboard.copyText(context, contents);
    context.read<MessageBloc>().add(StopMessageSelection(widget.chat.id));
  }

  Future<void> _deleteSelected(MessageLoaded state) async {
    final selected = state.messages
        .where((message) => state.selectedMessageIds.contains(message.id))
        .toList();
    final currentUserId = widget.currentUserId;
    if (selected.isEmpty || currentUserId == null) return;
    if (!widget.canManageMessages &&
        selected.any((message) => message.userId != currentUserId)) {
      return;
    }
    final entity = DeterminingContextService.getEntityKey();
    if (entity == null) return;
    final confirmed = await showConfirmationDialog(
      context,
      title: 'Удалить сообщения?',
      description: 'Выбрано: ${selected.length}',
      confirmText: 'Удалить',
      isDestructive: true,
      icon: CupertinoIcons.trash,
    );
    if (confirmed != true || !mounted) return;
    context.read<MessageBloc>().add(
      DeleteSelectedMessages(
        chatId: widget.chat.id,
        entityId: entity.entityId,
        entityType: entity.entityType,
        currentUserId: currentUserId,
        canManageMessages: widget.canManageMessages,
      ),
    );
  }

  Widget _selectionButton({
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
    bool filled = false,
  }) => Semantics(
    label: label,
    button: true,
    child: GlassIconButton(
      icon: icon,
      onTap: onTap,
      filled: filled,
      size: 36,
      borderRadius: BorderRadius.circular(20),
      hasBorderRadius: true,
    ),
  );

  Widget _buildSelectionInput(MessageLoaded state) {
    final count = state.selectedMessageIds.length;
    final selected = state.messages.where(
      (message) => state.selectedMessageIds.contains(message.id),
    );
    final canDelete =
        count > 0 &&
        widget.currentUserId != null &&
        (widget.canManageMessages ||
            selected.every(
              (message) => message.userId == widget.currentUserId,
            ));
    final bloc = context.read<MessageBloc>();
    return Padding(
      key: widget.inputKey,
      padding: const EdgeInsets.fromLTRB(
        _kFloatingPanelMargin,
        0,
        _kFloatingPanelMargin,
        _kFloatingPanelMargin,
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 36,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Text(
                'Выбрано: $count',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.mediumTextStyle.copyWith(color: AppColors.white),
              ),
            ),
          ),
          const SizedBox(width: 5),
          _selectionButton(
            label: 'Выбрать всё',
            icon: CupertinoIcons.check_mark_circled,
            onTap: () => bloc.add(SelectAllLoadedMessages(widget.chat.id)),
          ),
          const SizedBox(width: 5),
          _selectionButton(
            label: 'Копировать',
            icon: CupertinoIcons.doc_on_doc,
            onTap: count == 0 ? null : () => _copySelected(state),
            filled: count > 0,
          ),
          const SizedBox(width: 5),
          _selectionButton(
            label: 'Удалить',
            icon: CupertinoIcons.trash,
            onTap: canDelete ? () => _deleteSelected(state) : null,
          ),
          const SizedBox(width: 5),
          _selectionButton(
            label: 'Закрыть выделение',
            icon: CupertinoIcons.xmark,
            onTap: () => bloc.add(StopMessageSelection(widget.chat.id)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MessageBloc, MessageState>(
      builder: (context, state) {
        if (state is MessageLoaded &&
            state.chatId == widget.chat.id &&
            state.isSelecting) {
          return _buildSelectionInput(state);
        }
        return _buildInput(context);
      },
    );
  }

  Widget _inlineBotButton({
    required Key key,
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback? onTap,
  }) {
    return Semantics(
      label: label,
      button: true,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? AppColors.blurple
                : AppColors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            icon,
            size: 16,
            color: active ? AppColors.onBlurple : AppColors.greyple,
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required bool isInputAllowed,
    required BotChatState? botState,
  }) {
    final showCommandsBtn =
        isInputAllowed && botState?.hasCommands == true && !widget.hasEdit;
    final showKeyboardBtn =
        isInputAllowed && botState?.hasReplyKeyboard == true && !widget.hasEdit;
    final hasInlineButtons = showCommandsBtn || showKeyboardBtn;
    final placeholderText = isInputAllowed
        ? (botState?.replyKeyboard?.placeholder ?? 'Сообщение...')
        : getRestrictionMessage();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              if (placeholderText != null && placeholderText.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: widget.textController,
                      builder: (context, value, _) {
                        if (value.text.isNotEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: EdgeInsets.fromLTRB(
                            14,
                            10,
                            hasInlineButtons ? 6 : 14,
                            10,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              placeholderText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.mediumTextStyle.copyWith(
                                color: AppColors.greyple,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              CupertinoTextField(
                controller: widget.textController,
                contextMenuBuilder: (context, state) =>
                    MessageFormattingMenu.toolbar(
                      context,
                      state,
                      widget.textController,
                    ),
                inputFormatters: const [EmojiAtomicDeletionFormatter()],
                focusNode: widget.inputFocusNode,
                readOnly: !isInputAllowed,
                minLines: 1,
                maxLines: 5,
                padding: EdgeInsets.fromLTRB(
                  14,
                  10,
                  hasInlineButtons ? 6 : 14,
                  10,
                ),
                style: AppText.mediumTextStyle.copyWith(
                  color: widget.chat.isAnyBlocked
                      ? AppColors.white.withValues(alpha: 0.7)
                      : AppColors.white,
                ),
                decoration: null,
              ),
            ],
          ),
        ),
        if (hasInlineButtons)
          Padding(
            padding: const EdgeInsets.only(right: 6, bottom: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showCommandsBtn)
                  _inlineBotButton(
                    key: const ValueKey('bot_commands_menu_btn'),
                    label: 'Команды бота',
                    icon: CupertinoIcons.list_bullet,
                    active:
                        _commandMenuOpenManually || _slashCommandQuery != null,
                    onTap: () {
                      setState(() {
                        if (_slashCommandQuery != null) {
                          _slashCommandQuery = null;
                          _commandMenuOpenManually = false;
                        } else {
                          _commandMenuOpenManually = !_commandMenuOpenManually;
                        }
                      });
                    },
                  ),
                if (showCommandsBtn && showKeyboardBtn)
                  const SizedBox(width: 4),
                if (showKeyboardBtn)
                  _inlineBotButton(
                    key: const ValueKey('bot_keyboard_toggle_btn'),
                    label: 'Клавиатура бота',
                    icon: CupertinoIcons.square_grid_2x2,
                    active: botState!.isReplyKeyboardVisible,
                    onTap: widget.onToggleBotKeyboard,
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildInput(BuildContext context) {
    final bool isInputAllowed =
        !widget.chat.isService &&
        !widget.chat.isAnyBlocked &&
        !widget.isReconnect &&
        widget.canSendMessages &&
        (widget.hasEdit || _slowModeRemaining == 0);
    final botState = widget.botChatState;
    final visibleBotCommands = _visibleBotCommands(isInputAllowed);
    final showBotStartPanel =
        botState?.shouldShowStartPanel == true &&
        isInputAllowed &&
        !widget.hasEdit;
    final showBotReplyKeyboard =
        !showBotStartPanel &&
        isInputAllowed &&
        !widget.hasEdit &&
        botState?.hasReplyKeyboard == true &&
        botState?.isReplyKeyboardVisible == true;

    if (showBotStartPanel) {
      final startCommand = botState?.startCommand ?? '/start';
      final canCancel = botState?.canCancelStartPanel == true;
      return Padding(
        key: widget.inputKey,
        padding: const EdgeInsets.fromLTRB(
          _kFloatingPanelMargin,
          0,
          _kFloatingPanelMargin,
          _kFloatingPanelMargin,
        ),
        child: Row(
          children: [
            Expanded(
              child: CupertinoButton(
                key: const ValueKey('bot_start_btn'),
                padding: const EdgeInsets.symmetric(vertical: 12),
                color: AppColors.blurple,
                borderRadius: BorderRadius.circular(20),
                onPressed: () {
                  widget.onBotStart?.call();
                  widget.onSendMessage(Message(text: startCommand));
                },
                child: Text(
                  'Начать',
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.onBlurple,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (canCancel) ...[
              const SizedBox(width: 8),
              Semantics(
                label: 'Отменить запуск',
                button: true,
                child: CupertinoButton(
                  key: const ValueKey('bot_start_cancel_btn'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  color: AppColors.actionGrey,
                  borderRadius: BorderRadius.circular(20),
                  onPressed: widget.onBotStartCancel,
                  child: Icon(
                    CupertinoIcons.xmark,
                    size: 18,
                    color: AppColors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Padding(
      key: widget.inputKey,
      padding: const EdgeInsets.fromLTRB(
        _kFloatingPanelMargin,
        0,
        _kFloatingPanelMargin,
        _kFloatingPanelMargin,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.hasEdit) _buildEditBanner(),
          if (widget.hasAnswer) _buildAnswerBanner(widget.answerMessage),
          if (_hasBanner) const SizedBox(height: 6),
          if (widget.attachments.isNotEmpty)
            AttachmentContainer(
              attachments: widget.attachments,
              hasBanner: _hasBanner,
              onRemove: widget.onRemoveAttachment,
              onUpdate: widget.onUpdateAttachment,
            ),
          if (visibleBotCommands.isNotEmpty)
            BotCommandsPopover(
              commands: visibleBotCommands,
              onSelect: _selectBotCommand,
            ),
          if (_mentionQuery != null && widget.serverId != null)
            _buildChannelSuggestions(widget.serverId!, _mentionQuery!),
          if (_userMentionQuery != null)
            _buildUserSuggestions(_userMentionQuery!),
          if (_emojiQuery != null) _buildEmojiSuggestions(_emojiQuery!.text),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (isInputAllowed) ...[
                GlassIconButton(
                  icon: CupertinoIcons.add,
                  onTap: widget.onPickAttachment,
                  size: 36,
                  borderRadius: _getRadiusForButton,
                  hasBorderRadius: true,
                ),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: WinterFrostDecorator(
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(_hasBanner ? 8 : 20),
                    topRight: Radius.circular(_hasBanner ? 8 : 20),
                    bottomLeft: const Radius.circular(20),
                    bottomRight: const Radius.circular(20),
                  ),
                  showSnowCap: !_hasBanner && widget.attachments.isEmpty,
                  showFrost: true,
                  snowCapHeight: 7.5,
                  snowCapInset: 14,
                  child: ClipRRect(
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(_hasBanner ? 8 : 20),
                      topRight: Radius.circular(_hasBanner ? 8 : 20),
                      bottomLeft: const Radius.circular(20),
                      bottomRight: const Radius.circular(20),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.lightGrey,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(_hasBanner ? 8 : 20),
                          topRight: Radius.circular(_hasBanner ? 8 : 20),
                          bottomLeft: const Radius.circular(20),
                          bottomRight: const Radius.circular(20),
                        ),
                        border: Border.all(
                          color: AppColors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child:
                          (widget.chat.isService || !widget.canSendMessages) &&
                              !widget.isReconnect
                          ? Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Text(
                                widget.chat.isService
                                    ? 'Это служебный чат. Отправка сообщений недоступна.'
                                    : widget.isModerationMuted
                                    ? 'Вам временно запрещено отправлять сообщения и реакции'
                                    : 'У вас недостаточно прав, чтобы отправлять сообщения на этом канале',
                                style: AppText.mediumTextStyle.copyWith(
                                  color: AppColors.greyple,
                                ),
                              ),
                            )
                          : _buildInputField(
                              isInputAllowed: isInputAllowed,
                              botState: botState,
                            ),
                    ),
                  ),
                ),
              ),
              if (isInputAllowed) ...[
                const SizedBox(width: 5),
                !widget.isExtraPanelOpen
                    ? GlassIconButton(
                        icon: CupertinoIcons.smiley,
                        onTap: widget.onToggleExtraPanel,
                        borderRadius: _getRadiusForButton,
                        hasBorderRadius: true,
                      )
                    : GlassIconButton(
                        icon: CupertinoIcons.keyboard,
                        onTap: widget.onToggleExtraPanel,
                        borderRadius: _getRadiusForButton,
                        hasBorderRadius: true,
                      ),

                const SizedBox(width: 5),
                // 🎯 GestureDetector теперь управляет всем циклом записи
                GestureDetector(
                  key: _micButtonKey,
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    final message = Message(
                      text: widget.textController is MessageEditingController
                          ? (widget.textController as MessageEditingController)
                                .formattedText
                          : widget.textController.text,
                    );
                    if (widget.hasEdit) {
                      widget.onApplyEdit(message);
                    } else if (widget.hasNeedSend.value) {
                      widget.onSendMessage(message);
                    }
                    widget.textController.clear();
                  },
                  onLongPressStart: (details) {
                    if (!widget.hasEdit && !widget.hasNeedSend.value) {
                      _showVoiceRecorder();
                    }
                  },
                  onLongPressMoveUpdate: (details) {
                    if (_isRecording) {
                      _voiceRecorderKey.currentState?.updateDrag(
                        details.globalPosition,
                      );
                    }
                  },
                  onLongPressEnd: (details) {
                    if (_isRecording) {
                      _voiceRecorderKey.currentState?.endDrag();
                    }
                  },
                  onLongPressCancel: () {
                    if (_isRecording) {
                      _voiceRecorderKey.currentState?.cancelDrag();
                    }
                  },
                  child: ValueListenableBuilder<bool>(
                    valueListenable: widget.hasNeedSend,
                    builder: (context, hasText, _) {
                      return GlassIconButton(
                        icon: widget.hasEdit
                            ? CupertinoIcons.checkmark_alt
                            : hasText
                            ? CupertinoIcons.arrow_up
                            : CupertinoIcons.mic_solid,
                        filled: hasText || widget.hasEdit,
                        onTap: () {
                          if (!hasText && !widget.hasEdit) {
                            if (kIsWeb) _showVoiceRecorder();
                            return;
                          }
                          final message = Message(
                            text:
                                widget.textController
                                    is MessageEditingController
                                ? (widget.textController
                                          as MessageEditingController)
                                      .formattedText
                                : widget.textController.text,
                          );
                          if (widget.hasEdit) {
                            widget.onApplyEdit(message);
                          } else if (hasText) {
                            widget.onSendMessage(message);
                          }
                          widget.textController.clear();
                        },
                        size: 36,
                        borderRadius: _getRadiusForButton,
                        hasBorderRadius: true,
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
          if (showBotReplyKeyboard)
            BotReplyKeyboardView(
              keyboard: botState!.replyKeyboard!,
              enabled: isInputAllowed,
              onButtonTap: (text) {
                if (botState.replyKeyboard!.oneTime) {
                  widget.onHideBotKeyboard?.call();
                }
                widget.onSendMessage(Message(text: text));
              },
            ),
        ],
      ),
    );
  }

  Widget _buildEditBanner() {
    return InputBannerTop(
      title: 'Редактирование сообщения',
      icon: CupertinoIcons.pencil,
      onClose: widget.cancelBanner,
    );
  }

  Widget _buildAnswerBanner(Message? message) {
    if (message?.user == null) {
      return const SizedBox.shrink();
    }

    return InputBannerTop(
      title: 'Ответ ${message!.user!.displayName ?? ''}',
      icon: CupertinoIcons.arrow_turn_up_left,
      onClose: widget.cancelBanner,
    );
  }

  String? getRestrictionMessage() {
    String? displayName = widget.chat.user?.displayName;

    if (widget.chat.isService) {
      return 'Это служебный чат. Отправка сообщений недоступна.';
    }
    if (widget.isModerationMuted) {
      return 'Вам временно запрещено отправлять сообщения и реакции';
    }
    if (widget.isReconnect) {
      return "Соединение с сервером...";
    }
    if (widget.chat.user?.onlyIBlocked == true) {
      return 'Вы заблокировали пользователя $displayName';
    }
    if (widget.chat.user?.onlyTheyBlocked == true) {
      return 'Вас заблокировал пользователь $displayName';
    }
    if (widget.chat.user?.bothBlocked == true) {
      return 'Вы и пользователь $displayName заблокировали друг друга';
    }
    if (!widget.hasEdit && _slowModeRemaining > 0) {
      return 'Медленный режим · Следующее сообщение через ${formatSlowModeRemaining(_slowModeRemaining)}';
    }

    return null;
  }

  String formatSlowModeRemaining(int remaining) {
    final hours = remaining ~/ 3600;
    final minutes = (remaining % 3600) ~/ 60;
    final seconds = (remaining % 60).toString().padLeft(2, '0');
    return hours > 0
        ? '$hours:${minutes.toString().padLeft(2, '0')}:$seconds'
        : '$minutes:$seconds';
  }
}
