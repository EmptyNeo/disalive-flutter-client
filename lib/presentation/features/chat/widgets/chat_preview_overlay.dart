import 'dart:ui';

import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/chat_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/enums/user_status.dart';
import 'package:disalive/domain/models/channel_server.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/ui/action_item.dart';
import 'package:disalive/domain/repositories/message_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/presentation/bloc/theme/theme_cubit.dart';
import 'package:disalive/presentation/features/chat/bloc/chat_bloc.dart';
import 'package:disalive/presentation/features/chat/widgets/messages_list.dart';
import 'package:disalive/presentation/features/chat/widgets/separators/day_separator.dart';
import 'package:disalive/presentation/features/invites/bloc/invites_bloc.dart';
import 'package:disalive/presentation/features/message/message_item.dart';
import 'package:disalive/presentation/features/message/widgets/new_messages_separator.dart';
import 'package:disalive/presentation/features/reactions/bloc/preferred_reactions_bloc.dart';
import 'package:disalive/presentation/features/server/bloc/servers_bloc.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/utils/ui/message_grouper.dart';
import 'package:disalive/presentation/utils/ui/pluralize.dart';
import 'package:disalive/presentation/utils/ui/util_date.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/service_verified_badge.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Telegram-style оверлей предпросмотра чата/канала при долгом нажатии.
/// Загружает сообщения в режиме «только чтение» через [MessageRepository.get]
/// и принципиально не отправляет отметку прочтения (`lastIdReadMessage`).
class ChatPreviewOverlay extends StatefulWidget {
  final int chatId;
  final int entityId;
  final EntityType entityType;
  final String title;
  final String? avatarUrl;
  final String? avatarDecorationUrl;
  final ChatType? chatType;
  final bool isBookmark;
  final bool isGroup;
  final bool isService;
  final bool isChannel;
  final UserStatus? userStatus;
  final int unreadCount;
  final int? lastIdReadMessage;
  final List<Member>? members;
  final List<ActionItem> actions;
  final VoidCallback? onOpenChat;

  const ChatPreviewOverlay({
    super.key,
    required this.chatId,
    required this.entityId,
    required this.entityType,
    required this.title,
    this.avatarUrl,
    this.avatarDecorationUrl,
    this.chatType,
    this.isBookmark = false,
    this.isGroup = false,
    this.isService = false,
    this.isChannel = false,
    this.userStatus,
    this.unreadCount = 0,
    this.lastIdReadMessage,
    this.members,
    required this.actions,
    this.onOpenChat,
  });

  static Future<void> showForChat(
    BuildContext context, {
    required Chat chat,
    required List<ActionItem> actions,
    required VoidCallback onOpenChat,
  }) {
    return show(
      context,
      chatId: chat.id,
      entityId: chat.id,
      entityType: EntityType.chat,
      title: chat.name,
      avatarUrl: chat.urlAvatar,
      avatarDecorationUrl: chat.isPersonalChat
          ? chat.user?.avatarDecorationUrl
          : null,
      chatType: chat.type,
      isBookmark: chat.isSoloChat ?? false,
      isGroup: chat.isGroup,
      isService: chat.isService,
      isChannel: false,
      userStatus: chat.isPersonalChat ? chat.user?.status : null,
      unreadCount: chat.unreadCount,
      lastIdReadMessage: chat.member?.lastIdReadMessage,
      members: chat.members,
      actions: actions,
      onOpenChat: onOpenChat,
    );
  }

  static Future<void> showForChannel(
    BuildContext context, {
    required int serverId,
    required ChannelServer channel,
    required List<ActionItem> actions,
    VoidCallback? onOpenChannel,
  }) {
    final chatId = channel.chatId;
    if (chatId == null) return Future.value();
    return show(
      context,
      chatId: chatId,
      entityId: serverId,
      entityType: EntityType.server,
      title: channel.chatName ?? 'Канал',
      chatType: ChatType.channel,
      isGroup: true,
      isChannel: true,
      unreadCount: channel.newMessagesCount,
      lastIdReadMessage: channel.lastIdReadMessage,
      members: channel.members,
      actions: actions,
      onOpenChat: onOpenChannel,
    );
  }

  static Future<void> show(
    BuildContext context, {
    required int chatId,
    required int entityId,
    required EntityType entityType,
    required String title,
    String? avatarUrl,
    String? avatarDecorationUrl,
    ChatType? chatType,
    bool isBookmark = false,
    bool isGroup = false,
    bool isService = false,
    bool isChannel = false,
    UserStatus? userStatus,
    int unreadCount = 0,
    int? lastIdReadMessage,
    List<Member>? members,
    required List<ActionItem> actions,
    VoidCallback? onOpenChat,
  }) {
    HapticFeedback.mediumImpact();

    final providers = <BlocProvider>[
      if (_tryRead<ServersBloc>(context) case final bloc?)
        BlocProvider<ServersBloc>.value(value: bloc),
      if (_tryRead<ChatBloc>(context) case final bloc?)
        BlocProvider<ChatBloc>.value(value: bloc),
      if (_tryRead<InvitesBloc>(context) case final bloc?)
        BlocProvider<InvitesBloc>.value(value: bloc),
      if (_tryRead<PreferredReactionsBloc>(context) case final bloc?)
        BlocProvider<PreferredReactionsBloc>.value(value: bloc),
      if (_tryRead<ThemeCubit>(context) case final bloc?)
        BlocProvider<ThemeCubit>.value(value: bloc),
    ];

    final overlayWidget = ChatPreviewOverlay(
      chatId: chatId,
      entityId: entityId,
      entityType: entityType,
      title: title,
      avatarUrl: avatarUrl,
      avatarDecorationUrl: avatarDecorationUrl,
      chatType: chatType,
      isBookmark: isBookmark,
      isGroup: isGroup,
      isService: isService,
      isChannel: isChannel,
      userStatus: userStatus,
      unreadCount: unreadCount,
      lastIdReadMessage: lastIdReadMessage,
      members: members,
      actions: actions,
      onOpenChat: onOpenChat,
    );

    return Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: CupertinoColors.transparent,
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 170),
        pageBuilder: (routeContext, animation, secondaryAnimation) {
          final content = providers.isEmpty
              ? overlayWidget
              : MultiBlocProvider(providers: providers, child: overlayWidget);
          return _AnimatedPreviewBackdrop(
            animation: animation,
            child: content,
          );
        },
      ),
    );
  }

  static T? _tryRead<T extends StateStreamableSource<Object?>>(
    BuildContext context,
  ) {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  State<ChatPreviewOverlay> createState() => _ChatPreviewOverlayState();
}

class _AnimatedPreviewBackdrop extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;

  const _AnimatedPreviewBackdrop({
    required this.animation,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return AnimatedBuilder(
      animation: curved,
      builder: (context, _) {
        final t = curved.value;
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              key: const ValueKey('chat_preview_backdrop'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).maybePop(),
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 16 * t,
                  sigmaY: 16 * t,
                ),
                child: ColoredBox(
                  color: CupertinoColors.black.withValues(alpha: 0.48 * t),
                ),
              ),
            ),
            Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.93 + (0.07 * t),
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ChatPreviewOverlayState extends State<ChatPreviewOverlay>
    with SingleTickerProviderStateMixin {
  static const int _pageLimit = 30;
  static const double _dismissDistance = 95;
  static const double _dismissVelocity = 620;

  final ScrollController _scrollController = ScrollController();
  late final AnimationController _snapController;
  double _dragOffset = 0;

  List<Message> _messages = const [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _error;

  int? get _currentUserId => sl.isRegistered<UserRepository>()
      ? sl<UserRepository>().getCurrentUser()?.id
      : null;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _scrollController.addListener(_onScroll);
    _loadCachedAndFetch();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _snapController.dispose();
    super.dispose();
  }

  void _loadCachedAndFetch() {
    if (!sl.isRegistered<MessageRepository>()) {
      setState(() {
        _isLoading = false;
        _hasMore = false;
      });
      return;
    }

    final repo = sl<MessageRepository>();
    final cached = repo.getCached(widget.chatId);
    if (cached != null && cached.messages.isNotEmpty) {
      _messages = _normalizeMessages(cached.messages);
      _isLoading = false;
    }

    _fetchLatest();
  }

  Future<void> _fetchLatest() async {
    if (!sl.isRegistered<MessageRepository>()) return;
    if (_messages.isEmpty && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    final result = await sl<MessageRepository>().get(
      widget.chatId,
      widget.entityId,
      widget.entityType,
      _pageLimit,
      0,
      null,
      null,
      null,
    );
    if (!mounted) return;

    result.fold(
      (failure) {
        setState(() {
          _isLoading = false;
          if (_messages.isEmpty) {
            _error = failure.message;
          }
        });
      },
      (response) {
        final list = _normalizeMessages(response.messages);
        setState(() {
          _messages = list;
          _isLoading = false;
          _error = null;
          _hasMore = response.messages.length >= _pageLimit;
        });
      },
    );
  }

  Future<void> _loadOlder() async {
    if (_isLoadingMore || !_hasMore || _messages.isEmpty) return;
    if (!sl.isRegistered<MessageRepository>()) return;

    final oldestId = _messages
        .map((m) => m.id)
        .whereType<int>()
        .fold<int?>(null, (minId, id) => minId == null || id < minId ? id : minId);
    if (oldestId == null || oldestId <= 0) return;

    setState(() => _isLoadingMore = true);
    final result = await sl<MessageRepository>().get(
      widget.chatId,
      widget.entityId,
      widget.entityType,
      _pageLimit,
      oldestId,
      null,
      null,
      null,
    );
    if (!mounted) return;

    result.fold(
      (_) => setState(() => _isLoadingMore = false),
      (response) {
        final existingIds = _messages.map((m) => m.id).whereType<int>().toSet();
        final fresh = response.messages
            .where((m) => m.id == null || !existingIds.contains(m.id))
            .toList();
        setState(() {
          _messages = _normalizeMessages([..._messages, ...fresh]);
          _isLoadingMore = false;
          _hasMore = response.messages.length >= _pageLimit && fresh.isNotEmpty;
        });
      },
    );
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.maxScrollExtent - pos.pixels <= 120) {
      _loadOlder();
    }
  }

  List<Message> _normalizeMessages(List<Message> source) {
    final copy = List<Message>.of(source);
    copy.sort((a, b) {
      final idA = a.id;
      final idB = b.id;
      if (idA != null && idB != null && idA != idB) {
        return idB.compareTo(idA);
      }
      final timeA = UtilDate.parseDateTime(a.time);
      final timeB = UtilDate.parseDateTime(b.time);
      if (timeA != null && timeB != null) {
        return timeB.compareTo(timeA);
      }
      return 0;
    });
    return copy;
  }

  int? _resolveUnreadSeparatorIndex(List<Message> messages) {
    if (widget.unreadCount <= 0 || messages.isEmpty) return null;
    final lastReadId = widget.lastIdReadMessage;
    if (lastReadId != null && lastReadId > 0) {
      int? oldestUnreadIndex;
      for (int i = 0; i < messages.length; i++) {
        final id = messages[i].id;
        if (id != null && id > lastReadId) {
          oldestUnreadIndex = i;
        }
      }
      return oldestUnreadIndex;
    }
    final fallbackIndex = (widget.unreadCount - 1).clamp(0, messages.length - 1);
    return fallbackIndex;
  }

  bool _isSameDay(String? a, String? b) {
    final dateA = UtilDate.parseDateTime(a);
    final dateB = UtilDate.parseDateTime(b);
    if (dateA == null || dateB == null) return true;
    return dateA.year == dateB.year &&
        dateA.month == dateB.month &&
        dateA.day == dateB.day;
  }

  void _handleHeaderDragUpdate(DragUpdateDetails details) {
    if (_dragOffset <= 0 && details.delta.dy < 0) return;
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dy).clamp(0.0, 320.0);
    });
  }

  void _handleHeaderDragEnd(DragEndDetails details) {
    final velocity = details.velocity.pixelsPerSecond.dy;
    if (_dragOffset > _dismissDistance || velocity > _dismissVelocity) {
      Navigator.of(context).maybePop();
      return;
    }
    final start = _dragOffset;
    _snapController.reset();
    final anim = Tween<double>(begin: start, end: 0).animate(
      CurvedAnimation(parent: _snapController, curve: Curves.easeOutCubic),
    );
    void tick() {
      if (mounted) {
        setState(() => _dragOffset = anim.value);
      }
    }

    anim.addListener(tick);
    _snapController.forward().whenComplete(() {
      anim.removeListener(tick);
    });
  }

  void _openFullChat() {
    final callback = widget.onOpenChat;
    Navigator.of(context).pop();
    callback?.call();
  }

  void _runAction(ActionItem item) {
    Navigator.of(context).pop();
    item.onTap?.call();
  }

  String _subtitleText() {
    if (widget.unreadCount > 0) {
      final label = Pluralize.format(
        widget.unreadCount,
        'непрочитанное',
        'непрочитанных',
        'непрочитанных',
      );
      return '${widget.unreadCount} $label · без прочтения';
    }
    return 'Предпросмотр · без прочтения';
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final availableHeight =
        media.size.height - media.padding.top - media.padding.bottom - 24;

    final menuActions = <ActionItem>[
      if (widget.onOpenChat != null)
        ActionItem(
          icon: CupertinoIcons.chat_bubble_text,
          label: widget.isChannel ? 'Открыть канал' : 'Открыть чат',
          onTap: () => widget.onOpenChat?.call(),
        ),
      ...widget.actions,
    ];

    final maxMenuHeight = (availableHeight * 0.34).clamp(120.0, 300.0);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Transform.translate(
          offset: Offset(0, _dragOffset),
          child: Column(
            children: [
              Expanded(
                child: _buildPreviewCard(context),
              ),
              if (menuActions.isNotEmpty) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxMenuHeight),
                  child: _buildActionMenuCard(menuActions),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewCard(BuildContext context) {
    return Container(
      key: const ValueKey('chat_preview_card'),
      decoration: BoxDecoration(
        color: AppColors.mainBackground,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.white.withValues(alpha: 0.14),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: CupertinoColors.black.withValues(alpha: 0.38),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onOpenChat != null ? _openFullChat : null,
              onVerticalDragUpdate: _handleHeaderDragUpdate,
              onVerticalDragEnd: _handleHeaderDragEnd,
              child: _buildPreviewHeader(),
            ),
            Container(height: 0.6, color: AppColors.divider),
            Expanded(child: _buildMessagesBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewHeader() {
    return Container(
      color: AppColors.darkGrey.withValues(alpha: 0.55),
      padding: const EdgeInsets.fromLTRB(14, 8, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Row(
            children: [
              if (widget.isChannel)
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.actionGrey,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    CupertinoIcons.number,
                    size: 18,
                    color: AppColors.white,
                  ),
                )
              else
                BuildAvatar(
                  url: widget.avatarUrl,
                  decorationUrl: widget.avatarDecorationUrl,
                  chatType: widget.chatType,
                  isBookmark: widget.isBookmark,
                  isGroup: widget.isGroup,
                  wh: 34,
                  size: 20,
                  status: widget.userStatus,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: RichText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              children: EmojiTextParser.parse(
                                widget.title,
                                baseTextStyle: TextStyle(
                                  color: AppColors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                                emojiSize: 16,
                                animateEmoji: false,
                              ),
                            ),
                          ),
                        ),
                        if (widget.isService) ...[
                          const SizedBox(width: 4),
                          const ServiceVerifiedBadge(size: 14),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          CupertinoIcons.eye_slash,
                          size: 12,
                          color: widget.unreadCount > 0
                              ? AppColors.blurple
                              : AppColors.greyple,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            _subtitleText(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: widget.unreadCount > 0
                                  ? AppColors.blurple
                                  : AppColors.greyple,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.onOpenChat != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.actionGrey,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    CupertinoIcons.arrow_up_right,
                    size: 15,
                    color: AppColors.white,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMessagesBody() {
    if (_isLoading && _messages.isEmpty) {
      return const Center(child: CupertinoActivityIndicator());
    }

    if (_error != null && _messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.greyple, fontSize: 13),
              ),
              const SizedBox(height: 10),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                color: AppColors.actionGrey,
                borderRadius: BorderRadius.circular(12),
                onPressed: _fetchLatest,
                child: Text(
                  'Повторить',
                  style: TextStyle(color: AppColors.white, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_messages.isEmpty) {
      return Center(
        child: Text(
          'Сообщений пока нет',
          style: TextStyle(color: AppColors.greyple, fontSize: 14),
        ),
      );
    }

    final currentUserId = _currentUserId;
    final showSender = widget.isGroup || widget.isChannel;
    final grouped = MessageGrouper.group(
      _messages,
      isGroup: showSender,
      currentUserId: currentUserId,
    );
    final unreadSeparatorIndex = _resolveUnreadSeparatorIndex(_messages);
    final roleEntityKey = EntityKey(
      entityId: widget.entityId,
      entityType: widget.entityType,
    );

    return ListView.builder(
      key: const ValueKey('chat_preview_messages_list'),
      controller: _scrollController,
      reverse: true,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      itemCount: grouped.length + (_isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == grouped.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CupertinoActivityIndicator()),
          );
        }

        final item = grouped[index];
        final message = item.message;
        final olderMessage =
            index + 1 < grouped.length ? grouped[index + 1].message : null;
        final showDaySeparator =
            olderMessage == null ||
            !_isSameDay(message.time, olderMessage.time);
        final dayLabel = showDaySeparator
            ? UtilDate.formatDayTime(message.time, true)
            : null;
        final showUnreadSeparator = unreadSeparatorIndex == index;
        final isMine =
            currentUserId != null && message.userId == currentUserId;
        final isRead = currentUserId != null &&
            isMessageReadByAny(
              message: message,
              currentUserId: currentUserId,
              members: widget.members,
            );

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (dayLabel != null && dayLabel.isNotEmpty)
              DaySeparator(label: dayLabel),
            if (showUnreadSeparator) const NewMessagesSeparator(),
            AbsorbPointer(
              child: MessageItem(
                message: message,
                isMine: isMine,
                isRead: isRead,
                showSender: showSender,
                showTime: item.showTime,
                tailDirection: item.tailDirection,
                showAvatar: item.showAvatar,
                hasMessageAbove: item.hasMessageAbove,
                roleEntityKey: roleEntityKey,
                onStickerTap: (_) {},
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildActionMenuCard(List<ActionItem> items) {
    return Container(
      key: const ValueKey('chat_preview_actions_card'),
      decoration: BoxDecoration(
        color: AppColors.mainBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.white.withValues(alpha: 0.14),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: CupertinoColors.black.withValues(alpha: 0.34),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: items.length,
          separatorBuilder: (_, _) => Container(
            height: 0.5,
            margin: const EdgeInsets.symmetric(horizontal: 14),
            color: AppColors.divider,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            final color = item.isDestructive
                ? AppColors.errorRed
                : (item.color ?? AppColors.white);

            return CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              borderRadius: BorderRadius.zero,
              onPressed: () => _runAction(item),
              child: Row(
                children: [
                  Icon(item.icon, size: 19, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
