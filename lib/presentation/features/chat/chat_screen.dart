// lib/presentation/features/chat/chat_screen.dart
import 'dart:io';
import 'dart:async';
import 'dart:math' as math;
import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/action_type.dart';
import 'package:disalive/domain/enums/chat_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/enums/appeal_target_type.dart';
import 'package:disalive/data/repositories/local_chat_state_repository.dart';
import 'package:disalive/domain/enums/file_content_type.dart';
import 'package:disalive/domain/enums/file_type.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/channel_server.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/entity_access.dart';
import 'package:disalive/domain/models/file_message.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/permissions.dart';
import 'package:disalive/domain/models/responses/symbol_data.dart';
import 'package:disalive/domain/models/sticker_content.dart';
import 'package:disalive/domain/models/ui/chat_attachment.dart';
import 'package:disalive/domain/models/ui/meta_file_message.dart';
import 'package:disalive/domain/models/upload_file.dart';
import 'package:disalive/domain/repositories/chat_repository.dart';
import 'package:disalive/domain/repositories/chat_server_repository.dart';
import 'package:disalive/domain/repositories/channel_server_repository.dart';
import 'package:disalive/domain/repositories/members_repository.dart';
import 'package:disalive/domain/repositories/calls_repository.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/domain/services/determining_context_service.dart';
import 'package:disalive/domain/services/adult_content_access_service.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/features/chat/bloc/chat_bloc.dart';
import 'package:disalive/presentation/features/appeals/blocked_entity_notice.dart';
import 'package:disalive/presentation/features/chat/channel_send_access.dart';
import 'package:disalive/presentation/features/calls/bloc/call_participants_bloc.dart';
import 'package:disalive/presentation/features/calls/bloc/call_bloc.dart';
import 'package:disalive/presentation/features/calls/call_screen.dart';
import 'package:disalive/presentation/features/calls/widgets/call_activity_banner.dart';
import 'package:disalive/presentation/features/chat/screens/search_messages_screen.dart';
import 'package:disalive/presentation/features/bots/bloc/bot_chat_bloc.dart';
import 'package:disalive/presentation/features/chat/screens/pinned_messages_screen.dart';
import 'package:disalive/presentation/features/chat/widgets/chat_header.dart';
import 'package:disalive/presentation/features/chat/widgets/chat_input_area.dart';
import 'package:disalive/presentation/features/chat/widgets/messages_list.dart';
import 'package:disalive/presentation/features/chat/widgets/symbols/chat_extra_panel.dart';
import 'package:disalive/presentation/features/chat_server/bloc/chat_server_bloc.dart';
import 'package:disalive/presentation/features/gifs/bloc/gif_bloc.dart';
import 'package:disalive/presentation/features/invites/bloc/invites_bloc.dart';
import 'package:disalive/presentation/features/members/bloc/members_bloc.dart';
import 'package:disalive/presentation/features/members/moderation/entity_access_guard.dart';
import 'package:disalive/presentation/features/media_stats/bloc/media_stats_bloc.dart';
import 'package:disalive/presentation/features/message/bloc/message_bloc.dart';
import 'package:disalive/presentation/features/profile/determinant_profile_screen.dart';
import 'package:disalive/presentation/features/profile/bloc/profile_bloc.dart';
import 'package:disalive/presentation/features/reactions/bloc/preferred_reactions_bloc.dart';
import 'package:disalive/presentation/features/emojis/bloc/preferred_emojis_bloc.dart';
import 'package:disalive/presentation/features/server/bloc/servers_bloc.dart';
import 'package:disalive/presentation/features/stickers/bloc/stickers_pack_bloc.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/utils/id_generator.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:disalive/presentation/utils/ui/util_file.dart';
import 'package:disalive/presentation/widgets/emoji_text_editing_controller.dart';
import 'package:disalive/presentation/widgets/message_editing_controller.dart';
import 'package:disalive/presentation/widgets/adult_content_notice.dart';
import 'package:disalive/presentation/widgets/media_picker_bottom_sheet.dart';
import 'package:flutter/cupertino.dart';
import 'package:disalive/presentation/features/polls/poll_create_screen.dart';
import 'package:disalive/presentation/features/polls/bloc/poll_bloc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mime/mime.dart';
import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart' show RequestType;

/// Отступ для плавающих хэдера/поля ввода от краёв карточки чата.
const double _kFloatingPanelMargin = 8;

/// Начальный (минимальный) резерв под поле ввода снизу списка.
const double _kInputReserveMin = 76;

int? initialPositionForChat(Chat chat, int? savedPositionId) {
  if (chat.type == ChatType.channel) {
    return null;
  }
  return savedPositionId;
}

class ChatScreen extends StatefulWidget {
  final Chat chat;
  final ChannelServer? initialChannel;
  final ProfileBloc? profileBloc;
  final bool initiallyModerationMuted;
  final String? initialModerationMuteExpiresAt;
  final String? initialBotStartPayload;

  const ChatScreen({
    super.key,
    required this.chat,
    this.initialChannel,
    this.profileBloc,
    this.initiallyModerationMuted = false,
    this.initialModerationMuteExpiresAt,
    this.initialBotStartPayload,
  });

  static Future<void> openServerChannel(
    BuildContext context,
    ChannelServer channel,
    bool isReconnect,
  ) async {
    final chatId = channel.chatId;
    if (chatId == null) return;
    final serverId =
        channel.serverId ?? sl<ServerRepository>().selectedServerId;
    if (serverId == null) return;
    for (final server in sl<ServerRepository>().getCached()) {
      if (server.id == serverId && server.isServerBlocked) {
        await BlockedEntityNotice.show(
          context,
          type: AppealTargetType.server,
          id: serverId,
          name: server.name ?? 'Сервер',
        );
        return;
      }
    }
    final access = await checkEntityAccess(
      context,
      EntityKey(entityId: serverId, entityType: EntityType.server),
    );
    if (access == null || !context.mounted) return;
    final userIsAdult =
        sl.isRegistered<AdultContentAccessService>() &&
        sl<AdultContentAccessService>().isCurrentUserAdult;
    final server = sl<ServerRepository>().getByIdCached(serverId);
    if (channel.type == 'voice') {
      if (!channel.canAccess(userIsAdult: userIsAdult) ||
          server?.canAccess(userIsAdult: userIsAdult) == false) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Контент для взрослых'),
            content: const Text('Доступ к каналу запрещён.'),
            actions: [
              CupertinoDialogAction(
                child: const Text('Понятно'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
        return;
      }
      await CallScreen.open(
        context,
        chatId: chatId,
        entityKey: EntityKey(entityId: serverId, entityType: EntityType.server),
        title: channel.chatName ?? 'Голосовой канал',
      );
      return;
    }
    final cached = sl<ChatRepository>().getCached();
    final cachedChat = cached.where((item) => item.id == chatId).firstOrNull;
    final chat =
        cachedChat?.copyWith(
          type: ChatType.channel,
          name: channel.chatName ?? cachedChat.name,
          newMessagesCount: channel.newMessagesCount,
          member: (cachedChat.member ?? const Member()).copyWith(
            lastIdReadMessage: channel.lastIdReadMessage,
          ),
          members: channel.members,
        ) ??
        Chat(
          id: chatId,
          name: channel.chatName ?? 'Канал',
          type: ChatType.channel,
          newMessagesCount: channel.newMessagesCount,
          member: Member(lastIdReadMessage: channel.lastIdReadMessage),
          members: channel.members,
        );
    await open(
      context,
      chat,
      isReconnect,
      entityAccess: access,
      initialChannel: channel,
    );
  }

  static Future<void> open(
    BuildContext context,
    Chat chat,
    bool isReconnect, {
    EntityAccess? entityAccess,
    ChannelServer? initialChannel,
    String? initialBotStartPayload,
  }) async {
    if (chat.isGroup && chat.isChatBlocked) {
      await BlockedEntityNotice.show(
        context,
        type: AppealTargetType.group,
        id: chat.id,
        name: chat.name,
      );
      return;
    }
    var access = entityAccess;
    if (access == null && chat.type == ChatType.group) {
      access = await checkEntityAccess(
        context,
        EntityKey(entityId: chat.id, entityType: EntityType.chat),
      );
      if (access == null || !context.mounted) return;
    }
    if (access == null && chat.type == ChatType.channel) {
      final serverId = sl<ServerRepository>().selectedServerId;
      if (serverId == null) return;
      access = await checkEntityAccess(
        context,
        EntityKey(entityId: serverId, entityType: EntityType.server),
      );
      if (access == null || !context.mounted) return;
    }
    ChatBloc chatBloc = context.read<ChatBloc>();
    MessageBloc messageBloc = context.read<MessageBloc>();
    ChatServerBloc chatServerBloc = context.read<ChatServerBloc>();
    MembersBloc membersBloc = context.read<MembersBloc>();
    GifBloc gifBloc = context.read<GifBloc>();
    StickersPackBloc stickerBloc = context.read<StickersPackBloc>();
    PreferredReactionsBloc preferredReactionsBloc = context
        .read<PreferredReactionsBloc>();
    final preferredEmojisBloc = context.read<PreferredEmojisBloc>();
    final invitesBloc = context.read<InvitesBloc>();
    final mediaStatsBloc = context.read<MediaStatsBloc>();
    final serversBloc = context.read<ServersBloc>();
    ProfileBloc? profileBloc;
    try {
      profileBloc = BlocProvider.of<ProfileBloc>(context);
    } catch (_) {
      // Some standalone chat routes have no profile provider.
    }
    final callBloc = context.read<CallBloc>();
    final chatRepository = sl<ChatRepository>();
    final previousChat = chatRepository.getCurrentChat();
    final previousEntity = DeterminingContextService.getEntityKey();
    final previousMessages = messageBloc.state;
    chatRepository.setCurrentChat(chat);

    try {
      await SwipeToDismissRoute.push(
        context,
        (context) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: chatBloc),
            BlocProvider.value(value: messageBloc),
            BlocProvider.value(value: chatServerBloc),
            BlocProvider.value(value: membersBloc),
            BlocProvider.value(value: gifBloc),
            BlocProvider.value(value: stickerBloc),
            BlocProvider.value(value: preferredReactionsBloc),
            BlocProvider.value(value: preferredEmojisBloc),
            BlocProvider.value(value: invitesBloc),
            BlocProvider.value(value: mediaStatsBloc),
            BlocProvider.value(value: serversBloc),
            BlocProvider.value(value: callBloc),
          ],
          child: ChatScreen(
            chat: chat,
            initialChannel: initialChannel,
            profileBloc: profileBloc,
            initiallyModerationMuted: chat.member?.isChatMuted ?? false,
            initialModerationMuteExpiresAt: chat.member?.chatMuteExpiresAt,
            initialBotStartPayload: initialBotStartPayload,
          ),
        ),
      );
    } finally {
      // Экраны чатов могут лежать друг над другом. При закрытии верхнего
      // возвращаем контекст и сообщения чата, который остался под ним.
      if (chatRepository.isCurrentChat(chat.id) &&
          previousChat != null &&
          previousChat.id != chat.id) {
        chatRepository.setCurrentChat(previousChat);
        if (previousEntity != null) {
          if (previousMessages is MessageLoaded &&
              previousMessages.chatId == previousChat.id) {
            messageBloc.add(
              RestoreChatMessages(
                chatId: previousChat.id,
                entityId: previousEntity.entityId,
                entityType: previousEntity.entityType,
                previousState: previousMessages,
              ),
            );
          } else {
            messageBloc.add(
              GetMessages(
                chatId: previousChat.id,
                entityId: previousEntity.entityId,
                entityType: previousEntity.entityType,
                lastIdMessage: 0,
                limit: 25,
              ),
            );
          }
        }
      }
    }
  }

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final GlobalKey<MessagesListState> _messagesListKey =
      GlobalKey<MessagesListState>();
  late final MessageEditingController _textController;
  final ValueNotifier<bool> _hasNeedSend = ValueNotifier(false);
  final FocusNode _inputFocusNode = FocusNode();
  List<ChatAttachment> _attachments = [];
  final List<ChatAttachment> _deletedAttachments = [];
  int? _editingMessageId;
  Message? _answerMessage;
  bool isReconnect = false;
  int _lastHandledResyncNonce = 0;
  late final int? _draftUserId;
  Timer? _draftTimer;
  Timer? _typingIdleTimer;
  DateTime? _lastTypingSentAt;
  String _lastTypingText = '';
  bool _typingActive = false;
  final Map<int, String> _typingUsers = {};
  final Map<int, Timer> _typingExpiryTimers = {};
  StreamSubscription? _typingSubscription;
  bool _restoringDraft = false;
  int? _initialPositionId;
  ChatPosition? _initialPosition;

  late final MessageBloc _messageBloc;
  late final ChatBloc _chatBloc;
  late final CallParticipantsBloc _callParticipantsBloc;

  final GlobalKey _inputKey = GlobalKey();
  double _inputReserve = _kInputReserveMin;

  int? get _currentUserId => sl<UserRepository>().getCurrentUser()?.id;

  Future<void> _openMentionedChannel(int chatId) async {
    final serverId = _channelServerId;
    if (serverId == null || chatId == _currentChat.id) return;
    final repository = sl<ChannelServerRepository>();
    var channels = repository.getCached(serverId);
    if (!channels.any((channel) => channel.chatId == chatId)) {
      final result = await repository.get(serverId);
      result.fold((_) {}, (loaded) => channels = loaded);
    }
    if (!mounted) return;
    for (final channel in channels) {
      if (channel.chatId == chatId) {
        await ChatScreen.openServerChannel(context, channel, isReconnect);
        return;
      }
    }
  }

  bool get _hasEdit => _editingMessageId != null;

  bool get _hasAnswer => _answerMessage != null;

  Future<void> _openCall({bool withVideo = false}) async {
    if (!_canAccessChannel) return;
    final chat = _currentChat;
    final announceCall = !_callParticipantsBloc.state.hasParticipants(chat.id);
    final serverId = chat.type == ChatType.channel
        ? sl<ServerRepository>().selectedServerId
        : null;
    if (chat.type == ChatType.channel && serverId == null) return;
    final entityKey = EntityKey(
      entityId: serverId ?? chat.id,
      entityType: serverId == null ? EntityType.chat : EntityType.server,
    );
    _callParticipantsBloc.add(const StopWatchingCallParticipants());
    StreamSubscription<CallState>? cameraSubscription;
    if (withVideo) {
      final callBloc = context.read<CallBloc>();
      if (callBloc.state.status == CallStatus.connected) {
        if (!callBloc.state.cameraEnabled) {
          callBloc.add(const ToggleCallCamera());
        }
      } else {
        cameraSubscription = callBloc.stream.listen((state) {
          if (state.status == CallStatus.connected) {
            if (!state.cameraEnabled) callBloc.add(const ToggleCallCamera());
            cameraSubscription?.cancel();
          }
        });
      }
    }
    try {
      await CallScreen.open(
        context,
        chatId: chat.id,
        entityKey: entityKey,
        title: chat.name,
        lastIdMessage: chat.idLastMessage,
        announceCall: announceCall,
      );
    } finally {
      await cameraSubscription?.cancel();
      if (mounted) {
        _callParticipantsBloc.add(
          WatchCallParticipants(entityKey, chatId: chat.id),
        );
      }
    }
  }

  late Chat _currentChat;
  BotChatBloc? _botChatBloc;
  bool _blockedNoticeOpen = false;

  Future<void> _showBlockedAndLeave(
    AppealTargetType type,
    int id,
    String name,
  ) async {
    if (_blockedNoticeOpen || !mounted) return;
    _blockedNoticeOpen = true;
    await BlockedEntityNotice.show(context, type: type, id: id, name: name);
    if (mounted) Navigator.of(context).pop();
  }

  int? _channelServerId;
  ChannelServer? _channel;
  int? _channelRoleId;
  bool _channelRoleFromMemberEvent = false;
  StreamSubscription? _channelReadSubscription;
  StreamSubscription? _channelMessageSubscription;
  StreamSubscription? _channelAccessSubscription;
  StreamSubscription? _moderationSubscription;
  Timer? _moderationMuteTimer;
  late bool _isModerationMuted;

  bool get _canAccessChannel {
    final userIsAdult =
        sl.isRegistered<AdultContentAccessService>() &&
        sl<AdultContentAccessService>().isCurrentUserAdult;
    final server = _channelServerId == null
        ? null
        : sl<ServerRepository>().getByIdCached(_channelServerId!);
    return (_channel?.canAccess(userIsAdult: userIsAdult) ?? true) &&
        (server?.canAccess(userIsAdult: userIsAdult) ?? true);
  }

  bool get _canSendMessages =>
      !_currentChat.isService &&
      _canAccessChannel &&
      !_isModerationMuted &&
      (_currentChat.type != ChatType.channel ||
          canSendToChannel(
            channel: _channel,
            server: _channelServerId == null
                ? null
                : sl<ServerRepository>().getByIdCached(_channelServerId!),
            userId: _currentUserId,
            roleId: _channelRoleId,
          ));

  int get _slowModeRemainingSeconds {
    final seconds = _channel?.slowModeSeconds ?? 0;
    final value = _channel?.slowModeLastSentAt;
    if (seconds <= 0 || value == null || value.isEmpty) return 0;
    final hasTimezone =
        value.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(value);
    final sentAt = DateTime.tryParse(hasTimezone ? value : '${value}Z');
    if (sentAt == null) return 0;
    return (seconds -
            DateTime.now().toUtc().difference(sentAt.toUtc()).inSeconds)
        .clamp(0, seconds);
  }

  void _recordSlowModeMessageSent() {
    final channel = _channel;
    if (channel == null || channel.slowModeSeconds <= 0) return;
    setState(() {
      _channel = channel.copyWith(
        slowModeLastSentAt: DateTime.now().toUtc().toIso8601String(),
      );
    });
  }

  Future<void> _refreshChannelAccess() async {
    final serverId = _channelServerId;
    if (serverId == null) return;
    final result = await sl<ChannelServerRepository>().get(serverId);
    if (!mounted || _channelServerId != serverId) return;
    result.fold((_) {}, (channels) {
      final matching = channels.where((item) => item.chatId == _currentChat.id);
      setState(() => _channel = matching.isEmpty ? null : matching.first);
      _hideRestrictedInput();
    });
  }

  void _resyncCurrentChatMessages() {
    if (!mounted) return;
    final isServerChannel = _currentChat.type == ChatType.channel;
    final entityId = isServerChannel
        ? (_channelServerId ?? _currentChat.id)
        : _currentChat.id;
    final entityType = isServerChannel ? EntityType.server : EntityType.chat;

    if (isServerChannel) {
      unawaited(_refreshChannelAccess());
    }

    int? latestId;
    final msgState = _messageBloc.state;
    if (msgState is MessageLoaded && msgState.chatId == _currentChat.id) {
      for (final m in msgState.messages) {
        final id = m.id;
        if (id != null && id > 0 && (latestId == null || id > latestId)) {
          latestId = id;
        }
      }
    }

    _messageBloc.add(
      GetMessages(
        chatId: _currentChat.id,
        entityId: entityId,
        entityType: entityType,
        lastIdMessage: 0,
        newerThanId: latestId,
        showed: false,
      ),
    );
  }

  void _hideRestrictedInput() {
    if (_canSendMessages) return;
    _stopTyping();
    _inputFocusNode.unfocus();
    if (_isExtraPanelOpen) setState(() => _isExtraPanelOpen = false);
  }

  void _listenToModerationEvents() {
    final entityId = _currentChat.type == ChatType.channel
        ? _channelServerId
        : (_currentChat.type == ChatType.group ? _currentChat.id : null);
    if (entityId == null) return;
    _moderationSubscription = sl<WsEventBus>().subscribeToTable(
      table: 'EntityModeration',
      onData: (event) {
        final eventEntityId = DataParser.parseInt(event.data['entityId']);
        final eventEntityType = event.data['entityType'] as String?;
        final eventUserId = DataParser.parseInt(event.data['userId']);
        final action = event.data['action'] as String?;
        final expectedType = _currentChat.type == ChatType.channel
            ? 'server'
            : 'chat';
        if (!mounted ||
            eventEntityId != entityId ||
            eventEntityType != expectedType ||
            action != 'mute' && action != 'ban') {
          return;
        }
        final active = DataParser.parseBool(event.data['active']) ?? false;
        final isOwnBanExpiry =
            eventUserId == null && action == 'ban' && !active && event.isSelf;
        final userId = eventUserId ?? (isOwnBanExpiry ? _currentUserId : null);
        if (userId != _currentUserId) return;
        if (action == 'ban') {
          if (active) {
            unawaited(_showCurrentEntityBan(event.data));
          }
          return;
        }
        _setModerationMute(active, event.data['expiresAt'] as String?);
        if (active) _hideRestrictedInput();
      },
    );
  }

  Future<void> _showCurrentEntityBan(Map<String, dynamic> data) async {
    final isServerChannel = _currentChat.type == ChatType.channel;
    final entityId = isServerChannel
        ? _channelServerId ?? sl<ServerRepository>().selectedServerId
        : _currentChat.id;
    if (entityId == null) return;
    final entityType = isServerChannel ? EntityType.server : EntityType.chat;
    final entityKey = EntityKey(entityId: entityId, entityType: entityType);
    final serversBloc = isServerChannel ? context.read<ServersBloc>() : null;
    await showEntityBanNotice(
      context,
      entityKey: entityKey,
      access: EntityAccess(
        banned: true,
        banReason: data['reason'] as String?,
        banExpiresAt: data['expiresAt'] as String?,
      ),
    );
    if (!mounted) return;
    if (isServerChannel) serversBloc?.add(const SelectServer(null));
    Navigator.of(context).maybePop();
  }

  void _setModerationMute(bool active, String? expiresAt) {
    _moderationMuteTimer?.cancel();
    final expiry = _parseModerationExpiry(expiresAt);
    final isActive =
        active && (expiry == null || expiry.isAfter(DateTime.now()));
    if (mounted) {
      setState(() {
        _isModerationMuted = isActive;
        if (_currentChat.type == ChatType.group) {
          final member = (_currentChat.member ?? const Member()).copyWith(
            isChatMuted: isActive,
            chatMuteExpiresAt: expiresAt,
            clearChatMuteExpiresAt: !isActive || expiresAt == null,
          );
          _currentChat = _currentChat.copyWith(member: member);
          sl<ChatRepository>().setCurrentChat(_currentChat);
          final userId = _currentUserId;
          if (userId != null) {
            _chatBloc.add(
              UpdateMemberInChat(
                chatId: _currentChat.id,
                userId: userId,
                member: member,
                isSelf: true,
              ),
            );
          }
        }
      });
    }
    if (!isActive || expiry == null) return;
    _moderationMuteTimer = Timer(expiry.difference(DateTime.now()), () {
      if (mounted) _setModerationMute(false, null);
    });
  }

  DateTime? _parseModerationExpiry(String? value) {
    if (value == null || value.isEmpty) return null;
    final hasTimezone =
        value.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(value);
    final parsed = DateTime.tryParse(hasTimezone ? value : '${value}Z');
    return parsed?.toLocal();
  }

  bool _hasUnread(Chat chat) {
    if (chat.type == ChatType.channel) {
      return (chat.newMessagesCount ?? 0) > 0;
    }
    final lastRead = chat.member?.lastIdReadMessage ?? 0;
    return lastRead > 0 && (chat.idLastMessage ?? 0) > lastRead;
  }

  bool _isExtraPanelOpen = false;
  final double _extraPanelHeight = 335;

  bool get _canManageMessages {
    if (_currentChat.type == ChatType.channel) {
      final serverId = _channelServerId;
      if (serverId == null) return false;
      final server = sl<ServerRepository>().getByIdCached(serverId);
      return server?.isServerOwner == true ||
          server?.hasPermission(GeneralPermissions.manageMessages) == true;
    }

    return _currentChat.isOwner ||
        _currentChat.member?.role?.hasPermission(
              GeneralPermissions.manageMessages,
            ) ==
            true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _draftUserId = _currentUserId;
    sl<LocalChatStateRepository>().allowDraftsForUser(_draftUserId);
    _currentChat = widget.chat;
    _isModerationMuted = widget.initiallyModerationMuted;
    var muteExpiresAt = widget.initialModerationMuteExpiresAt;
    final moderationEntityId = _currentChat.type == ChatType.channel
        ? _channelServerId ?? sl<ServerRepository>().selectedServerId
        : (_currentChat.type == ChatType.group ? _currentChat.id : null);
    final moderationEntityType = _currentChat.type == ChatType.channel
        ? EntityType.server
        : EntityType.chat;
    final membersState = context.read<MembersBloc>().state;
    if (moderationEntityId != null &&
        membersState is MembersLoaded &&
        membersState.entityId == moderationEntityId &&
        membersState.entityType == moderationEntityType) {
      final currentMember = membersState.members
          .where((member) => member.fkUser == _currentUserId)
          .firstOrNull;
      if (currentMember?.isChatMuted != null) {
        _isModerationMuted = currentMember!.isChatMuted!;
        muteExpiresAt = currentMember.chatMuteExpiresAt;
      }
    }
    if (_currentChat.type == ChatType.group &&
        _currentChat.member?.isChatMuted != null) {
      _isModerationMuted = _currentChat.member!.isChatMuted!;
      muteExpiresAt = _currentChat.member!.chatMuteExpiresAt;
    }
    if (_isModerationMuted) {
      _scheduleInitialModerationMuteExpiry(muteExpiresAt);
    }
    if (_currentChat.type == ChatType.channel) {
      _channelServerId = sl<ServerRepository>().selectedServerId;
      _channel = widget.initialChannel;
      _channelRoleId = sl<ServerRepository>().selectedServer?.roleId;
      final cached = _channelServerId == null
          ? <ChannelServer>[]
          : sl<ChannelServerRepository>().getCached(_channelServerId!);
      for (final channel in cached) {
        if (channel.chatId == _currentChat.id) {
          _channel ??= channel;
          break;
        }
      }
      unawaited(_refreshChannelAccess());
      if (_channelServerId != null) {
        unawaited(_restoreServerMuteFromMemberCache(_channelServerId!));
      }
    }
    _textController = MessageEditingController();
    _textController.addListener(_onTextChanged);

    _messageBloc = context.read<MessageBloc>();
    _chatBloc = context.read<ChatBloc>();
    final wsState = context.read<ChatServerBloc>().state;
    if (wsState is ChatServerConnected) {
      _lastHandledResyncNonce = wsState.resyncNonce;
    }
    if (sl.isRegistered<BotChatBloc>()) {
      _botChatBloc = sl<BotChatBloc>()
        ..add(
          LoadBotChatCommands(
            chatId: _currentChat.id,
            isPersonalChat:
                _channelServerId == null &&
                (_currentChat.isPersonalChat ||
                    _currentChat.type == ChatType.personal),
          ),
        );
      if (widget.initialBotStartPayload != null &&
          widget.initialBotStartPayload!.isNotEmpty) {
        _botChatBloc!.add(SetBotPendingStart(widget.initialBotStartPayload));
      }
      final currentMessages = _messageBloc.state;
      if (currentMessages is MessageLoaded &&
          currentMessages.chatId == _currentChat.id) {
        _botChatBloc!.add(SyncBotChatMessages(currentMessages.messages));
      }
    }
    _callParticipantsBloc = CallParticipantsBloc(sl<CallsRepository>());
    if (_currentChat.isSoloChat != true) {
      final serverId = _currentChat.type == ChatType.channel
          ? sl<ServerRepository>().selectedServerId
          : null;
      if (_currentChat.type != ChatType.channel || serverId != null) {
        _callParticipantsBloc.add(
          WatchCallParticipants(
            EntityKey(
              entityId: serverId ?? _currentChat.id,
              entityType: serverId == null
                  ? EntityType.chat
                  : EntityType.server,
            ),
            chatId: _currentChat.id,
          ),
        );
      }
    }
    if (_currentChat.type == ChatType.channel) _listenToChannelEvents();
    _listenToModerationEvents();
    _listenToTypingEvents();
    _restoreDraft();
    final savedPosition = sl<LocalChatStateRepository>().getChatPosition(
      _draftUserId,
      widget.chat.id,
    );
    _initialPosition = _currentChat.type == ChatType.channel
        ? null
        : savedPosition;
    _initialPositionId = _initialPosition?.kind == ChatPositionKind.message
        ? _initialPosition?.id
        : _initialPosition?.kind == ChatPositionKind.historyAction
        ? _initialPosition?.aroundMessageId
        : null;
    _loadInitial();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureInput());
    context.read<PreferredReactionsBloc>().add(const LoadPreferredReactions());

    _inputFocusNode.addListener(_handleFocusChange);
  }

  void _scheduleInitialModerationMuteExpiry(String? expiresAt) {
    final expiry = _parseModerationExpiry(expiresAt);
    if (expiry == null) return;
    final remaining = expiry.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _isModerationMuted = false;
      return;
    }
    _moderationMuteTimer = Timer(remaining, () {
      if (mounted) _expireModerationMute();
    });
  }

  Future<void> _restoreServerMuteFromMemberCache(int serverId) async {
    final members = await sl<MembersRepository>().getCached(
      EntityKey(entityId: serverId, entityType: EntityType.server),
    );
    if (!mounted || _channelServerId != serverId) return;
    final currentMember = members
        .where((member) => member.fkUser == _currentUserId)
        .firstOrNull;
    if (currentMember?.isChatMuted == null) return;
    _setModerationMute(
      currentMember!.isChatMuted!,
      currentMember.chatMuteExpiresAt,
    );
  }

  void _expireModerationMute() {
    _setModerationMute(false, null);
    final entityId = _currentChat.type == ChatType.channel
        ? _channelServerId
        : _currentChat.id;
    final entityType = _currentChat.type == ChatType.channel
        ? EntityType.server
        : EntityType.chat;
    final userId = _currentUserId;
    if (entityId == null || userId == null) return;
    context.read<MembersBloc>().add(
      MemberModerationUpdatedEvent(
        entityId: entityId,
        entityType: entityType,
        userId: userId,
        action: 'mute',
        active: false,
      ),
    );
  }

  void _listenToChannelEvents() {
    final bus = sl<WsEventBus>();
    _channelAccessSubscription = bus.subscribeToTable(
      table: 'ChannelsServer',
      onData: (event) {
        final raw = event.data['channel'];
        final channelData = raw is Map ? raw : const <String, dynamic>{};
        final channelId = DataParser.parseInt(
          channelData['id'] ?? event.data['channelId'],
        );
        final chatId = DataParser.parseInt(channelData['chatId']);
        if (channelId == _channel?.id || chatId == _currentChat.id) {
          unawaited(_refreshChannelAccess());
        }
      },
    );
    _channelReadSubscription = bus.subscribe(
      table: 'ChatMembers',
      action: ActionType.update,
      onData: (event) {
        if (event.data['entityType'] == 'server' &&
            DataParser.parseInt(event.data['entityId']) == _channelServerId &&
            (DataParser.parseBool(event.data['isSelf']) ?? event.isSelf)) {
          final rawSelf = event.data['member'];
          if (rawSelf is Map && rawSelf.containsKey('fkRole')) {
            final nextRoleId = DataParser.parseInt(rawSelf['fkRole']);
            _channelRoleFromMemberEvent = true;
            if (nextRoleId != _channelRoleId && mounted) {
              setState(() => _channelRoleId = nextRoleId);
              _hideRestrictedInput();
            }
          }
        }
        if (event.data['entityType'] != 'server' ||
            DataParser.parseInt(event.data['chatId']) != _currentChat.id) {
          return;
        }
        final raw = event.data['member'];
        if (raw is! Map) return;
        final memberData = Map<String, dynamic>.from(raw);
        final isSelf =
            DataParser.parseBool(event.data['isSelf']) ?? event.isSelf;
        final readerId = DataParser.parseInt(
          event.data['userId'] ?? memberData['userId'] ?? memberData['fkUser'],
        );
        final readId = DataParser.parseInt(memberData['lastIdReadMessage']);
        if (readId != null && (readerId != null || isSelf)) {
          final currentMembers = List<Member>.from(
            _currentChat.members ?? const [],
          );
          final readerIndex = readerId == null
              ? -1
              : currentMembers.indexWhere(
                  (member) => member.fkUser == readerId,
                );
          final currentReaderRead = readerIndex < 0
              ? -1
              : (currentMembers[readerIndex].lastIdReadMessage ?? 0);
          if (readId > currentReaderRead) {
            final updatedReader = readerIndex < 0
                ? Member(
                    fkUser: readerId,
                    lastIdReadMessage: readId,
                    isSelf: isSelf,
                  )
                : currentMembers[readerIndex].copyWith(
                    lastIdReadMessage: readId,
                    isSelf: isSelf,
                  );
            if (readerIndex < 0) {
              currentMembers.add(updatedReader);
            } else {
              currentMembers[readerIndex] = updatedReader;
            }
            _currentChat = _currentChat.copyWith(members: currentMembers);
          }
        }
        if (!isSelf) {
          if (mounted) setState(() {});
          return;
        }
        if (readId == null) return;
        final previousRead = _currentChat.member?.lastIdReadMessage ?? 0;
        if (readId < previousRead) return;
        final loaded = _messageBloc.state;
        final isThisChatLoaded =
            loaded is MessageLoaded && loaded.chatId == _currentChat.id;
        final readMessages = isThisChatLoaded
            ? loaded.messages.where((message) {
                final id = message.id;
                return id != null && id > previousRead && id <= readId;
              }).length
            : 0;
        final newestLoaded = isThisChatLoaded && loaded.messages.isNotEmpty
            ? loaded.messages.first.id ?? 0
            : 0;
        final latestId = math.max(
          _currentChat.idLastMessage ?? 0,
          newestLoaded,
        );
        final serverCount = DataParser.parseInt(memberData['newMessagesCount']);
        final nextCount =
            serverCount ??
            (latestId > 0 && readId >= latestId
                ? 0
                : math.max(
                    0,
                    (_currentChat.newMessagesCount ?? 0) - readMessages,
                  ));
        if (!mounted) return;
        setState(() {
          _currentChat = _currentChat.copyWith(
            member: (_currentChat.member ?? const Member()).copyWith(
              lastIdReadMessage: readId,
            ),
            newMessagesCount: nextCount,
          );
        });
      },
    );
    _channelMessageSubscription = bus.subscribe(
      table: 'Message',
      action: ActionType.create,
      onData: (event) {
        final raw = event.data['message'];
        if (raw is! Map) return;
        final message = Map<String, dynamic>.from(raw);
        final chatId = DataParser.parseInt(
          message['chatId'] ?? event.data['chatId'],
        );
        final id = DataParser.parseInt(message['id']);
        if (chatId != _currentChat.id || id == null || !mounted) return;
        if (id <= (_currentChat.idLastMessage ?? 0)) return;
        setState(() {
          _currentChat = _currentChat.copyWith(
            idLastMessage: id,
            newMessagesCount:
                (_currentChat.newMessagesCount ?? 0) + (event.isSelf ? 0 : 1),
          );
          if (event.isSelf &&
              _channel != null &&
              _channel!.slowModeSeconds > 0) {
            _channel = _channel!.copyWith(
              slowModeLastSentAt:
                  message['time'] as String? ??
                  DateTime.now().toUtc().toIso8601String(),
            );
          }
        });
      },
    );
  }

  void _handleFocusChange() {
    if (!_inputFocusNode.hasFocus) _stopTyping();
    if (_isExtraPanelOpen && _inputFocusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isExtraPanelOpen && _inputFocusNode.hasFocus) {
          SystemChannels.textInput.invokeMethod('TextInput.hide');
        }
      });
    }
  }

  void _onTextChanged() {
    _onChangedNeedSend();
    _scheduleDraftSave();
    _updateTypingFromText();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureInput());
  }

  bool _sendTyping(bool isTyping) {
    final socket = sl<ChatServerRepository>();
    if (!socket.isConnected) return false;
    socket.send({
      'nameAction': 'UpdateTyping',
      'chatId': _currentChat.id,
      'isTyping': isTyping,
    });
    return true;
  }

  void _stopTyping() {
    _typingIdleTimer?.cancel();
    _typingIdleTimer = null;
    if (!_typingActive) return;
    _typingActive = false;
    _lastTypingSentAt = null;
    _sendTyping(false);
  }

  void _updateTypingFromText() {
    final text = _textController.text;
    if (text == _lastTypingText) return;
    _lastTypingText = text;
    if (_restoringDraft ||
        !_canSendMessages ||
        _currentChat.isSoloChat == true ||
        text.trim().isEmpty) {
      _stopTyping();
      return;
    }

    final now = DateTime.now();
    if (!_typingActive ||
        _lastTypingSentAt == null ||
        now.difference(_lastTypingSentAt!) >= const Duration(seconds: 3)) {
      if (_sendTyping(true)) {
        _typingActive = true;
        _lastTypingSentAt = now;
      }
    }
    _typingIdleTimer?.cancel();
    _typingIdleTimer = Timer(const Duration(seconds: 3), _stopTyping);
  }

  void _listenToTypingEvents() {
    _typingSubscription = sl<WsEventBus>().subscribeToTable(
      table: 'Typing',
      onData: (event) {
        if (!mounted ||
            DataParser.parseInt(event.data['chatId']) != _currentChat.id) {
          return;
        }
        final userId = DataParser.parseInt(event.data['userId']);
        if (userId == null || userId == _currentUserId) return;
        _typingExpiryTimers.remove(userId)?.cancel();
        if (event.data['isTyping'] != true) {
          if (_typingUsers.remove(userId) != null) setState(() {});
          return;
        }
        final name = (event.data['displayName'] as String?)?.trim();
        final displayName = name == null || name.isEmpty ? 'Участник' : name;
        if (_typingUsers[userId] != displayName) {
          setState(() => _typingUsers[userId] = displayName);
        }
        _typingExpiryTimers[userId] = Timer(const Duration(seconds: 6), () {
          _typingExpiryTimers.remove(userId);
          if (mounted && _typingUsers.remove(userId) != null) setState(() {});
        });
      },
    );
  }

  void _restoreDraft() {
    final draft = sl<LocalChatStateRepository>().getDraft(
      _draftUserId,
      widget.chat.id,
    );
    if (draft == null) return;
    _restoringDraft = true;
    _textController.text = draft.text;
    _attachments = draft.attachments
        .where(
          (attachment) =>
              attachment.file == null || attachment.file!.existsSync(),
        )
        .toList();
    _deletedAttachments.addAll(draft.deletedAttachments);
    _answerMessage = draft.answerMessage;
    _editingMessageId = draft.editingMessageId;
    _onChangedNeedSend();
    _restoringDraft = false;
  }

  void _scheduleDraftSave() {
    if (_restoringDraft) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 300), _saveDraft);
  }

  void _saveDraft() {
    _draftTimer?.cancel();
    sl<LocalChatStateRepository>().saveDraft(
      _draftUserId,
      widget.chat.id,
      ChatDraft(
        text: _textController.formattedText,
        attachments: List.of(_attachments),
        deletedAttachments: List.of(_deletedAttachments),
        answerMessage: _answerMessage,
        editingMessageId: _editingMessageId,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _stopTyping();
      _saveDraft();
    }
  }

  void _savePosition(ChatPosition position) {
    sl<LocalChatStateRepository>().saveChatPosition(
      _draftUserId,
      widget.chat.id,
      position,
    );
  }

  void _onChangedNeedSend() {
    final hasText = _textController.text.trim().isNotEmpty;
    final hasAttachments = _attachments.isNotEmpty;
    _hasNeedSend.value = hasAttachments || hasText;
  }

  void _measureInput() {
    if (!mounted) return;
    final box = _inputKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final measured = box.size.height + _kFloatingPanelMargin;
    if ((measured - _inputReserve).abs() > 1) {
      setState(() => _inputReserve = measured);
    }
  }

  void _toggleExtraPanel({bool requestFocus = true}) {
    if (!_canSendMessages) return;
    setState(() {
      _isExtraPanelOpen = !_isExtraPanelOpen;
    });
    if (_isExtraPanelOpen) {
      _botChatBloc?.add(const HideBotReplyKeyboard());
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (_isExtraPanelOpen) {
        if (requestFocus) {
          _inputFocusNode.requestFocus();
          SystemChannels.textInput.invokeMethod('TextInput.hide');
        }
      } else {
        if (requestFocus) {
          _inputFocusNode.requestFocus();
          SystemChannels.textInput.invokeMethod('TextInput.show');
        }
      }
    });
  }

  void _insertEmoji(String fullEmojiId) {
    // Гарантируем, что поле активно, а клавиатура скрыта
    _inputFocusNode.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => SystemChannels.textInput.invokeMethod('TextInput.hide'),
    );

    final currentText = _textController.text;
    final currentSelection = _textController.selection;

    final insertPosition = currentSelection.isCollapsed
        ? currentSelection.start
        : currentText.length;

    final emojiWithSpace = '$fullEmojiId ';

    final newText = currentText.replaceRange(
      currentSelection.start,
      currentSelection.end,
      emojiWithSpace,
    );

    _textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: insertPosition + emojiWithSpace.length,
      ),
    );

    _onTextChanged();
  }

  void _deleteLastEmojiOrChar() {
    _textController.value = const EmojiAtomicDeletionFormatter().deleteBackward(
      _textController.value,
    );
  }

  Future<void> _onSearchTap() async {
    final selectedMessage = await SearchMessagesScreen.open(
      context,
      _currentChat,
      onTapSticker,
      _sendInviteRequest,
    );

    if (selectedMessage != null && mounted) {
      // Передаём управление в MessagesList для навигации с подсветкой
      _messagesListKey.currentState?.navigateToPublic(
        selectedMessage.id,
        highlight: true,
      );
    }
  }

  Future<void> _onPinnedTap() async {
    final selectedMessage = await PinnedMessagesScreen.open(
      context,
      _currentChat,
      onTapSticker,
      _sendInviteRequest,
    );
    if (selectedMessage != null && mounted) {
      _messagesListKey.currentState?.navigateToPublic(
        selectedMessage.id,
        highlight: true,
      );
    }
  }

  void _openMessageFromMediaFilter(int messageId) {
    if (!mounted) return;
    final chatRoute = ModalRoute.of(context);
    if (chatRoute == null) return;
    Navigator.of(context).popUntil((route) => route == chatRoute);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _messagesListKey.currentState?.navigateToPublic(
          messageId,
          highlight: true,
        );
      }
    });
  }

  void _loadInitial() {
    final entity = DeterminingContextService.getEntityKey();
    if (entity == null) return;
    final originalLastIdRead = _currentChat.member?.lastIdReadMessage ?? 0;
    final lastReadId = math.max(
      0,
      originalLastIdRead - 2,
    ); // -2 для того, чтобы загрузить немного старых
    final hasUnread = _hasUnread(_currentChat);
    final initialAroundId =
        _initialPositionId ??
        (hasUnread && originalLastIdRead > 0 ? lastReadId : null);

    _messageBloc.add(
      GetMessages(
        chatId: widget.chat.id,
        entityId: entity.entityId,
        entityType: entity.entityType,
        lastIdMessage: 0,
        aroundId: initialAroundId,
        limit: 25,
      ),
    );
  }

  @override
  void dispose() {
    _stopTyping();
    _typingSubscription?.cancel();
    for (final timer in _typingExpiryTimers.values) {
      timer.cancel();
    }
    _callParticipantsBloc.close();
    _botChatBloc?.close();
    _channelReadSubscription?.cancel();
    _channelMessageSubscription?.cancel();
    _channelAccessSubscription?.cancel();
    _moderationSubscription?.cancel();
    _moderationMuteTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _saveDraft();
    _inputFocusNode.removeListener(_handleFocusChange);
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _hasNeedSend.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 🎯 1. Оборачиваем весь экран в PopScope для перехвата кнопки "Назад"
    return PopScope(
      // Разрешаем стандартный pop (выход из экрана) ТОЛЬКО если панель закрыта
      canPop: !_isExtraPanelOpen,

      // 🎯 2. Перехватываем действие "Назад"
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          _saveDraft();
          return;
        }

        if (_isExtraPanelOpen) {
          // Если панель открыта, закрываем её и возвращаем фокус/клавиатуру
          _toggleExtraPanel(requestFocus: false);
        }
      },

      child: MultiBlocListener(
        listeners: [
          BlocListener<MessageBloc, MessageState>(
            bloc: _messageBloc,
            listenWhen: (previous, current) =>
                current is MessageLoaded && current.chatId == _currentChat.id,
            listener: (context, state) {
              if (state is MessageLoaded && state.chatId == _currentChat.id) {
                _botChatBloc?.add(SyncBotChatMessages(state.messages));
              }
            },
          ),
          if (_botChatBloc != null)
            BlocListener<BotChatBloc, BotChatState>(
              bloc: _botChatBloc,
              listenWhen: (previous, current) =>
                  previous.isReplyKeyboardVisible !=
                      current.isReplyKeyboardVisible ||
                  previous.shouldShowStartPanel !=
                      current.shouldShowStartPanel ||
                  previous.replyKeyboard != current.replyKeyboard,
              listener: (context, state) {
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _measureInput(),
                );
              },
            ),
          BlocListener<MessageBloc, MessageState>(
            bloc: _messageBloc,
            listenWhen: (previous, current) {
              final wasSelecting =
                  previous is MessageLoaded &&
                  previous.chatId == _currentChat.id &&
                  previous.isSelecting;
              final isSelecting =
                  current is MessageLoaded &&
                  current.chatId == _currentChat.id &&
                  current.isSelecting;
              return wasSelecting != isSelecting;
            },
            listener: (context, state) {
              if (state is MessageLoaded && state.isSelecting) {
                _inputFocusNode.unfocus();
                if (_isExtraPanelOpen) {
                  setState(() => _isExtraPanelOpen = false);
                }
              }
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _measureInput(),
              );
            },
          ),
          if (widget.profileBloc != null)
            BlocListener<ProfileBloc, ProfileState>(
              bloc: widget.profileBloc,
              listener: (context, state) {
                setState(() {});
                _hideRestrictedInput();
              },
            ),
          BlocListener<ServersBloc, ServersState>(
            listener: (context, state) {
              if (_channelServerId == null || state is! ServersLoaded) return;
              final matching = state.servers.where(
                (server) => server.id == _channelServerId,
              );
              if (matching.isEmpty) return;
              if (matching.first.isServerBlocked) {
                unawaited(
                  _showBlockedAndLeave(
                    AppealTargetType.server,
                    matching.first.id!,
                    matching.first.name ?? 'Сервер',
                  ),
                );
                return;
              }
              setState(() {
                if (!_channelRoleFromMemberEvent) {
                  _channelRoleId = matching.first.roleId;
                }
              });
              _hideRestrictedInput();
            },
          ),
          BlocListener<ChatBloc, ChatState>(
            listener: (context, state) {
              if (state is ChatLoaded) {
                if (_currentChat.type == ChatType.channel) return;
                final updatedChat = state.chats.firstWhere(
                  (c) => c.id == _currentChat.id,
                  orElse: () => _currentChat,
                );

                if (updatedChat != _currentChat) {
                  setState(() {
                    _currentChat = updatedChat;
                  });
                  if (updatedChat.isGroup && updatedChat.isChatBlocked) {
                    unawaited(
                      _showBlockedAndLeave(
                        AppealTargetType.group,
                        updatedChat.id,
                        updatedChat.name,
                      ),
                    );
                  }
                }
              }
            },
          ),
          BlocListener<ChatServerBloc, ChatServerState>(
            listener: (context, state) {
              final shouldShowReconnect = state is! ChatServerConnected;

              if (isReconnect != shouldShowReconnect) {
                setState(() {
                  isReconnect = shouldShowReconnect;
                });
              }

              if (state is ChatServerConnected &&
                  state.resyncNonce > _lastHandledResyncNonce) {
                _lastHandledResyncNonce = state.resyncNonce;
                _resyncCurrentChatMessages();
              }
            },
          ),
        ],
        child: CupertinoPageScaffold(
          backgroundColor: CupertinoColors.transparent,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 6.0,
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: AppColors.backgroundGradient == null
                      ? AppColors.mainBackground
                      : null,
                  gradient: AppColors.backgroundGradient,
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.12),
                    width: 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: !_canAccessChannel
                            ? const Padding(
                                padding: EdgeInsets.fromLTRB(16, 86, 16, 16),
                                child: Align(
                                  alignment: Alignment.center,
                                  child: AdultContentNotice(
                                    description: 'Доступ к каналу запрещён.',
                                  ),
                                ),
                              )
                            : BlocBuilder<
                                CallParticipantsBloc,
                                CallParticipantsState
                              >(
                                bloc: _callParticipantsBloc,
                                buildWhen: (previous, current) =>
                                    previous.hasParticipants(_currentChat.id) !=
                                    current.hasParticipants(_currentChat.id),
                                builder: (context, callState) =>
                                    RepaintBoundary(
                                      child: MessagesList(
                                        key: _messagesListKey,
                                        messageBloc: _messageBloc,
                                        chatBloc: _chatBloc,
                                        chat: _currentChat,
                                        currentUserId: _currentUserId,
                                        initialAroundId:
                                            _hasUnread(_currentChat)
                                            ? (_currentChat
                                                      .member
                                                      ?.lastIdReadMessage ??
                                                  0)
                                            : null,
                                        initialPositionId: _initialPositionId,
                                        initialPosition: _initialPosition,
                                        onPositionSettled: _savePosition,
                                        inputReserve:
                                            _inputReserve +
                                            (_isExtraPanelOpen
                                                ? _extraPanelHeight
                                                : 0),
                                        headerReserve:
                                            callState.hasParticipants(
                                              _currentChat.id,
                                            )
                                            ? 116
                                            : 64,
                                        onSendMessage: _onSendMessage,
                                        onEditMessage: _onEditMessage,
                                        onDeleteMessage: _onDeleteMessage,
                                        onAnswerMessage: _onAnswerMessage,
                                        canReply: _canSendMessages,
                                        canManageMessages: _canManageMessages,
                                        canReact:
                                            !_currentChat.isService &&
                                            !_isModerationMuted,
                                        onFocusInput: _focusInput,
                                        onUnfocusInput: _unfocusInput,
                                        onStickerTap: onTapSticker,
                                        onInviteMention: _sendInviteRequest,
                                        onChannelTap: _channelServerId == null
                                            ? null
                                            : _openMentionedChannel,
                                      ),
                                    ),
                              ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child:
                            BlocBuilder<
                              CallParticipantsBloc,
                              CallParticipantsState
                            >(
                              bloc: _callParticipantsBloc,
                              buildWhen: (previous, current) =>
                                  previous.participants
                                      .forChat(_currentChat.id)
                                      .length !=
                                  current.participants
                                      .forChat(_currentChat.id)
                                      .length,
                              builder: (context, callState) =>
                                  BlocBuilder<CallBloc, CallState>(
                                    builder: (context, activeCall) {
                                      final isCurrentCall =
                                          activeCall.chatId ==
                                              _currentChat.id &&
                                          (activeCall.status ==
                                                  CallStatus.connected ||
                                              activeCall.status ==
                                                  CallStatus.connecting);
                                      return Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          ChatHeader(
                                            chat: _currentChat,
                                            isReconnect: isReconnect,
                                            typingNames: _typingUsers.values
                                                .toList(),
                                            hasActiveCall: callState
                                                .hasParticipants(
                                                  _currentChat.id,
                                                ),
                                            isCurrentCall: isCurrentCall,
                                            onCallTap:
                                                _canAccessChannel &&
                                                    !(_currentChat
                                                            .isPersonalChat &&
                                                        (_currentChat
                                                                .user
                                                                ?.isDeleted ??
                                                            false))
                                                ? _openCall
                                                : null,
                                            onTap: () =>
                                                DeterminantProfileScreen.open(
                                                  context,
                                                  chat: widget.chat,
                                                  onMessageTap:
                                                      _openMessageFromMediaFilter,
                                                ),
                                            onSearchTap: _onSearchTap,
                                            onPinnedTap: _onPinnedTap,
                                            onVideoCallTap:
                                                _canAccessChannel &&
                                                    _currentChat.isSoloChat ==
                                                        false &&
                                                    !_currentChat.isService
                                                ? () =>
                                                      _openCall(withVideo: true)
                                                : null,
                                          ),
                                          if (callState.hasParticipants(
                                            _currentChat.id,
                                          ))
                                            CallActivityBanner(
                                              participantCount: callState
                                                  .participants
                                                  .forChat(_currentChat.id)
                                                  .length,
                                              isCurrentCall: isCurrentCall,
                                              onJoin: _openCall,
                                            ),
                                        ],
                                      );
                                    },
                                  ),
                            ),
                      ),
                      if (_canAccessChannel)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOutCubic,
                            height: _isExtraPanelOpen ? _extraPanelHeight : 0,
                            child: _isExtraPanelOpen
                                ? ChatExtraPanel(
                                    height: _extraPanelHeight,
                                    onClose: _toggleExtraPanel,
                                    onTapEmoji: (emoji) {
                                      _insertEmoji(emoji.token);
                                    },
                                    onTapSticker: onTapSticker,
                                    onTapGif: (gif) {
                                      final optimisticFileMessage = FileMessage(
                                        id: -1,
                                        messageId: null,
                                        pathFile: gif.fullUrl,
                                        originalName: 'gif',
                                        size: 0,
                                        unit: 'B',
                                        fileType: FileType.image,
                                        contentType: FileContentType.gif,
                                        duration: 0,
                                        isSpoiler: 0,
                                      );

                                      final symbolData = SymbolData(
                                        filePath: gif.fullUrl,
                                        typeFile: FileContentType.gif,
                                      );

                                      final message = Message(
                                        attachments: [optimisticFileMessage],
                                        symbolData: symbolData,
                                      );

                                      _onSendMessage(message);
                                    },
                                    onBackspace: _deleteLastEmojiOrChar,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      if (_canAccessChannel)
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                          left: 0,
                          right: 0,
                          bottom: _isExtraPanelOpen ? _extraPanelHeight : 0,
                          child: _botChatBloc == null
                              ? _buildChatInputArea(isReconnect, null)
                              : BlocBuilder<BotChatBloc, BotChatState>(
                                  bloc: _botChatBloc,
                                  builder: (context, botChatState) =>
                                      _buildChatInputArea(
                                        isReconnect,
                                        botChatState,
                                      ),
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
    );
  }

  Widget _buildChatInputArea(bool isReconnect, BotChatState? botChatState) {
    return ChatInputArea(
      key: const ValueKey('chat_input_area'),
      chat: _currentChat,
      currentUserId: _currentUserId,
      canManageMessages: _canManageMessages,
      channel: _channel,
      serverId: _channelServerId,
      inputKey: _inputKey,
      textController: _textController,
      hasEdit: _hasEdit,
      hasAnswer: _hasAnswer,
      answerMessage: _answerMessage,
      hasNeedSend: _hasNeedSend,
      cancelBanner: _cancelBanner,
      onSendMessage: _onSendMessage,
      onApplyEdit: _onApplyEdit,
      inputFocusNode: _inputFocusNode,
      isReconnect: isReconnect,
      canSendMessages: _canSendMessages,
      isModerationMuted: _isModerationMuted,
      attachments: _attachments,
      onPickAttachment: _pickAttachments,
      onRemoveAttachment: (attachment) {
        setState(() {
          if (!attachment.isNew && attachment.id != null) {
            attachment.isDeleted = true;
            _deletedAttachments.add(attachment);
          }
          _attachments.remove(attachment);
          _scheduleDraftSave();
          WidgetsBinding.instance.addPostFrameCallback((_) => _measureInput());
        });
      },
      onUpdateAttachment: (updatedAttachment) {
        setState(() {
          final index = _attachments.indexWhere((a) {
            if (a.id != null && updatedAttachment.id != null) {
              return a.id == updatedAttachment.id;
            }
            if (a.file != null && updatedAttachment.file != null) {
              return a.file!.path == updatedAttachment.file!.path;
            }
            return false;
          });
          if (index != -1) {
            _attachments[index] = updatedAttachment;
          }
          _scheduleDraftSave();
        });
        WidgetsBinding.instance.addPostFrameCallback((_) => _measureInput());
      },
      onSendVoiceMessage: _onSendVoiceMessage,
      onToggleExtraPanel: _toggleExtraPanel,
      onHideKeyboard: () {
        if (_inputFocusNode.hasFocus) {
          _inputFocusNode.unfocus();
        }
      },
      isExtraPanelOpen: _isExtraPanelOpen,
      botChatState: botChatState,
      onToggleBotKeyboard: () {
        final nextVisible = !(botChatState?.isReplyKeyboardVisible ?? false);
        if (nextVisible) {
          _inputFocusNode.unfocus();
          if (_isExtraPanelOpen) {
            setState(() => _isExtraPanelOpen = false);
          }
        }
        _botChatBloc?.add(const ToggleBotReplyKeyboard());
      },
      onHideBotKeyboard: () => _botChatBloc?.add(const HideBotReplyKeyboard()),
      onBotStart: () => _botChatBloc?.add(const MarkBotChatStarted()),
      onBotStartCancel: () => _botChatBloc?.add(const CancelBotPendingStart()),
    );
  }

  void onTapSticker(StickerContent sticker) {
    final optimisticFileMessage = FileMessage(
      id: -1,
      messageId: null,
      pathFile: sticker.urlPath,
      originalName: 'sticker',
      size: 0,
      unit: 'B',
      fileType: FileType.image,
      contentType: FileContentType.sticker,
      duration: 0,
      isSpoiler: 0,
    );

    final symbolData = SymbolData(
      filePath: sticker.urlPath,
      typeFile: FileContentType.sticker,
      packId: sticker.packId,
    );

    final message = Message(
      attachments: [optimisticFileMessage],
      symbolData: symbolData,
    );

    _onSendMessage(message);
  }

  void _focusInput() {
    if (!_canSendMessages) return;
    _inputFocusNode.requestFocus();
  }

  void _unfocusInput() {
    _inputFocusNode.unfocus();
  }

  Future<void> _pickAttachments() => _pickMediaAttachments();

  bool get _canCreatePoll {
    if (!_canSendMessages || _currentChat.isService) return false;
    if (_currentChat.type == ChatType.personal ||
        _currentChat.type == ChatType.solo) {
      return true;
    }
    if (_currentChat.type == ChatType.channel) {
      final server = _channelServerId == null
          ? null
          : sl<ServerRepository>().getByIdCached(_channelServerId!);
      return server?.isServerOwner == true ||
          server?.hasPermission(GeneralPermissions.createPolls) == true;
    }
    final member = _currentChat.member;
    return _currentChat.isOwner ||
        member?.role?.hasPermission(GeneralPermissions.createPolls) == true ||
        member?.roles.any(
              (role) =>
                  role.hasPermission(GeneralPermissions.createPolls) ||
                  role.hasPermission('administrator'),
            ) ==
            true;
  }

  Future<void> _openPollCreate() async {
    if (!_canCreatePoll) return;
    final entity = DeterminingContextService.getEntityKey();
    if (entity == null) return;
    sl<PollBloc>();
    final message = await SwipeToDismissRoute.push<Message>(
      context,
      (_) => PollCreateScreen(chatId: _currentChat.id, entity: entity),
    );
    if (!mounted || message == null) return;
    _messageBloc.add(
      CreateMessage(
        chatId: _currentChat.id,
        entityId: entity.entityId,
        entityType: entity.entityType,
        localGeneratedId: '',
        message: message,
        isWs: true,
      ),
    );
  }

  Future<void> _pickMediaAttachments() async {
    final files = await MediaPickerBottomSheet.open(
      context: context,
      type: RequestType.all,
      allowMultiple: true,
      onCreatePoll: _canCreatePoll ? _openPollCreate : null,
    );

    if (!mounted) return;
    if (files != null && files.isNotEmpty) {
      final sizes = await Future.wait(files.map((file) => file.length()));
      if (!mounted) return;
      setState(() {
        for (var index = 0; index < files.length; index++) {
          final file = files[index];
          final name = file.name;

          final mimeType = lookupMimeType(name);
          final fileType = FileType.fromMimeType(mimeType);

          final sizeBytes = sizes[index];
          (double, String) unit = UtilFile.getFileSizeAndUnit(sizeBytes);

          _attachments.add(
            ChatAttachment(
              file: file,
              name: name,
              size: unit.$1,
              unit: unit.$2,
              fileType: fileType,
              contentType: FileContentType.defaultFile,
            ),
          );
        }
      });
      final hasAttachments = _attachments.isNotEmpty;
      if (hasAttachments) {
        _hasNeedSend.value = hasAttachments;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureInput());
      _scheduleDraftSave();
    }
  }

  List<FileMessage> convertFilesToAttachments(
    List<ChatAttachment> attachments,
  ) {
    final localAttachments = <FileMessage>[];
    for (int i = 0; i < attachments.length; i++) {
      final att = attachments[i];
      if (!att.isDeleted) {
        localAttachments.add(att.toFileMessage(i));
      }
    }
    return localAttachments;
  }

  void _onSendMessage(Message message) {
    if (!_canSendMessages || _slowModeRemainingSeconds > 0) return;
    final entity = DeterminingContextService.getEntityKey();
    if (entity == null) return;
    _stopTyping();
    _recordSlowModeMessageSent();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _messagesListKey.currentState?.handleScrollToBottom(animated: false);
    });

    var localGeneratedId = message.localGeneratedId ?? IdGenerator.generateId();

    final metaNewFiles = <MetaFileMessage>[];
    final newFilesList = <UploadFile>[];

    if (message.attachments != null && message.attachments!.isNotEmpty) {
      for (int i = 0; i < message.attachments!.length; i++) {
        final att = message.attachments![i];
        if (att.pathFile != null && att.pathFile!.isNotEmpty) {
          if (!kIsWeb && File(att.pathFile!).existsSync()) {
            final file = File(att.pathFile!);
            newFilesList.add(UploadFile.fromPath(file.path));
            metaNewFiles.add(
              MetaFileMessage(
                index: i,
                duration: att.duration,
                isSpoiler: att.isSpoiler == 1,
                deleted: false,
                changed: false,
              ),
            );
          }
        }
      }
    }
    // 🎯 2. Иначе берем файлы из текущего состояния _attachments (стандартная новая отправка)
    else {
      int fileIndex = 0;
      for (final att in _attachments) {
        if (att.isNew && !att.isDeleted) {
          newFilesList.add(att.file!);
          metaNewFiles.add(
            MetaFileMessage(
              index: fileIndex,
              duration: att.duration,
              isSpoiler: att.isSpoiler,
              deleted: false,
              changed: false,
            ),
          );
          fileIndex++;
        }
      }
    }

    final localAttachments =
        (message.attachments != null && message.attachments!.isNotEmpty)
        ? message.attachments!
        : convertFilesToAttachments(_attachments);

    final localMessage = Message(
      localGeneratedId: localGeneratedId,
      chatId: widget.chat.id,
      userId: _currentUserId,
      text: message.text,
      time: DateTime.now().toUtc().toString(),
      answerMessageId: message.answerMessageId ?? _answerMessage?.getId,
      answerMessage: message.answerMessage ?? _answerMessage,
      attachments: localAttachments.isEmpty ? null : localAttachments,
      newFiles: newFilesList.isEmpty ? null : newFilesList,
      metaNewFilesMessage: metaNewFiles.isEmpty ? null : metaNewFiles,
      user: sl<UserRepository>().getCurrentUser(),
    );

    _messageBloc.add(
      CreateMessage(
        chatId: widget.chat.id,
        entityId: entity.entityId,
        entityType: entity.entityType,
        localGeneratedId: localGeneratedId,
        message: localMessage,
        symbolData: message.symbolData,
      ),
    );

    if (_answerMessage != null || _attachments.isNotEmpty) {
      _cancelBanner();
    }

    _clearAllAttachments();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _messagesListKey.currentState?.scrollToBottom(animated: true);
    });
  }

  void _sendInviteRequest(String text) {
    if (!_canSendMessages) return;
    final entity = DeterminingContextService.getEntityKey();
    if (entity == null) return;
    final localId = IdGenerator.generateId();
    _messageBloc.add(
      CreateMessage(
        chatId: widget.chat.id,
        entityId: entity.entityId,
        entityType: entity.entityType,
        localGeneratedId: localId,
        message: Message(
          localGeneratedId: localId,
          chatId: widget.chat.id,
          userId: _currentUserId,
          text: text,
          time: DateTime.now().toUtc().toString(),
          user: sl<UserRepository>().getCurrentUser(),
        ),
      ),
    );
  }

  void _onEditMessage(Message message) {
    if (_isExtraPanelOpen) {
      _toggleExtraPanel();
    }

    _textController.text = message.text ?? '';
    _textController.selection = TextSelection.fromPosition(
      TextPosition(offset: _textController.text.length),
    );

    setState(() {
      _answerMessage = null;
      _editingMessageId = message.id;

      _attachments = (message.attachments ?? []).map((fileMsg) {
        return ChatAttachment(
          id: fileMsg.id,
          file: null,
          url: fileMsg.urlPath,
          name: fileMsg.originalName ?? 'Файл',
          size: fileMsg.size ?? 0,
          unit: fileMsg.unit ?? 'Б',
          fileType: fileMsg.fileType,
          contentType: fileMsg.contentType,
          duration: fileMsg.duration,
          isSpoiler: fileMsg.isSpoiler == 1,
          isDeleted: false,
        );
      }).toList();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _measureInput());
    _scheduleDraftSave();
  }

  void _onSendVoiceMessage(UploadFile file, double durationSeconds) async {
    if (!_canSendMessages || _slowModeRemainingSeconds > 0) return;
    final entity = DeterminingContextService.getEntityKey();
    if (entity == null) return;
    _recordSlowModeMessageSent();
    var localGeneratedId = IdGenerator.generateId();
    final bytes = await file.length();
    final (sizeVal, sizeUnit) = UtilFile.getFileSizeAndUnit(bytes);

    // 🎯 1. Формируем списки для отправки на сервер (как мы делали с обычными файлами)
    final newFilesList = <UploadFile>[file];
    final metaNewFilesList = <MetaFileMessage>[
      MetaFileMessage(
        index: 0,
        name: file.name,
        duration: durationSeconds,
        isSpoiler: false,
        deleted: false,
        changed: false,
      ),
    ];

    // 🎯 2. Создаем локальное сообщение для мгновенного отображения в чате
    final localMessage = Message(
      localGeneratedId: localGeneratedId,
      chatId: widget.chat.id,
      userId: _currentUserId,
      text: '',
      time: DateTime.now().toUtc().toString(),
      answerMessageId: _answerMessage?.getId,
      answerMessage: _answerMessage,
      attachments: [
        FileMessage(
          id: -1,
          messageId: null,
          pathFile: file.previewUrl ?? file.path,
          originalName: file.name,
          size: sizeVal,
          unit: sizeUnit,
          fileType: FileType.audio,
          contentType: FileContentType.voice,
          duration: durationSeconds,
          isSpoiler: 0,
          mimeType: file.mimeType,
        ),
      ],
      newFiles: newFilesList,
      metaNewFilesMessage: metaNewFilesList,
    );

    _messageBloc.add(
      CreateMessage(
        chatId: widget.chat.id,
        entityId: entity.entityId,
        entityType: entity.entityType,
        localGeneratedId: localGeneratedId,
        message: localMessage,
      ),
    );

    if (_answerMessage != null) {
      _cancelBanner();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _messagesListKey.currentState?.scrollToBottom(animated: true);
    });
  }

  void _clearAllAttachments() {
    setState(() {
      _attachments.clear();
      _deletedAttachments.clear();
    });
    _scheduleDraftSave();
  }

  void _cancelBanner() {
    setState(() {
      if (_editingMessageId != null && _attachments.any((a) => a.id != null)) {
        _attachments.removeWhere((att) => att.id != null);

        _deletedAttachments.clear();
      }
      _editingMessageId = null;
      _answerMessage = null;
    });
    _textController.clear();
    _scheduleDraftSave();
    _unfocusInput();

    WidgetsBinding.instance.addPostFrameCallback((_) => _measureInput());
  }

  void _onApplyEdit(Message message) {
    if (!_canSendMessages) return;
    if (_editingMessageId == null) return;
    final entity = DeterminingContextService.getEntityKey();
    if (entity == null) return;
    _stopTyping();

    final metaCurrentFiles = <MetaFileMessage>[];
    final metaNewFiles = <MetaFileMessage>[];
    final newFilesList = <UploadFile>[];

    final allAttachments = [..._attachments, ..._deletedAttachments];

    int fileIndex = 0;
    for (final att in allAttachments) {
      if (att.isNew && !att.isDeleted) {
        newFilesList.add(att.file!);
        metaNewFiles.add(
          MetaFileMessage(
            index: fileIndex,
            name: att.name,
            duration: att.duration,
            isSpoiler: att.isSpoiler,
            deleted: false,
            changed: false,
          ),
        );
        fileIndex++;
      } else if (!att.isNew) {
        metaCurrentFiles.add(
          MetaFileMessage(
            id: att.id,
            name: att.name,
            duration: att.duration,
            isSpoiler: att.isSpoiler,
            deleted: att.isDeleted,
            changed: att.isChanged && !att.isDeleted,
          ),
        );
      }
    }

    final localAttachments = convertFilesToAttachments(_attachments);

    final updatedMessage = Message(
      id: _editingMessageId,
      chatId: widget.chat.id,
      text: message.text,
      attachments: localAttachments,
      metaCurrentFilesMessage: metaCurrentFiles.isEmpty
          ? null
          : metaCurrentFiles,
      metaNewFilesMessage: metaNewFiles.isEmpty ? null : metaNewFiles,
      newFiles: newFilesList.isEmpty ? null : newFilesList,
    );

    _messageBloc.add(
      UpdateMessage(
        chatId: widget.chat.id,
        entityId: entity.entityId,
        entityType: entity.entityType,
        message: updatedMessage,
      ),
    );

    _clearAllAttachments();

    _cancelBanner();
  }

  void _onDeleteMessage(Message message) {
    final entity = DeterminingContextService.getEntityKey();
    if (entity == null) return;
    _messageBloc.add(
      DeleteMessage(
        chatId: widget.chat.id,
        entityId: entity.entityId,
        entityType: entity.entityType,
        messageId: message.id,
        localGeneratedId: message.localGeneratedId,
      ),
    );
  }

  void _onAnswerMessage(Message message) {
    if (!_canSendMessages) return;
    if (_isExtraPanelOpen) {
      _toggleExtraPanel();
    }

    setState(() {
      _editingMessageId = null;
      _answerMessage = message;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusInput();
      _measureInput();
    });
    _scheduleDraftSave();
  }
}
