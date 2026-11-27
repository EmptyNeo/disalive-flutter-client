import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/enums/ui/message_tail_direction.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/models/sticker_content.dart';
import 'package:disalive/domain/repositories/chat_repository.dart';
import 'package:disalive/domain/repositories/message_pin_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/domain/services/determining_context_service.dart';
import 'package:disalive/presentation/features/invites/bloc/invites_bloc.dart';
import 'package:disalive/presentation/features/message/message_item.dart';
import 'package:disalive/presentation/features/message/bloc/message_bloc.dart';
import 'package:disalive/presentation/features/server/bloc/servers_bloc.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PinnedMessagesScreen extends StatefulWidget {
  const PinnedMessagesScreen({
    super.key,
    required this.chat,
    required this.onStickerTap,
    this.onInviteMention,
    required this.messageBloc,
  });

  final Chat chat;
  final ValueChanged<StickerContent> onStickerTap;
  final ValueChanged<String>? onInviteMention;
  final MessageBloc messageBloc;

  static Future<Message?> open(
    BuildContext context,
    Chat chat,
    ValueChanged<StickerContent> onStickerTap,
    ValueChanged<String>? onInviteMention,
  ) {
    final invitesBloc = context.read<InvitesBloc>();
    final serversBloc = context.read<ServersBloc>();
    final messageBloc = context.read<MessageBloc>();
    return SwipeToDismissRoute.push<Message>(
      context,
      (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: invitesBloc),
          BlocProvider.value(value: serversBloc),
          BlocProvider.value(value: messageBloc),
        ],
        child: PinnedMessagesScreen(
          chat: chat,
          onStickerTap: onStickerTap,
          onInviteMention: onInviteMention,
          messageBloc: messageBloc,
        ),
      ),
    );
  }

  @override
  State<PinnedMessagesScreen> createState() => _PinnedMessagesScreenState();
}

class _PinnedMessagesScreenState extends State<PinnedMessagesScreen> {
  static const _pageSize = 25;
  final ScrollController _scrollController = ScrollController();
  late final int _chatId;
  late final EntityKey _entityKey;
  final List<Message> _messages = [];
  bool _loading = false;
  bool _hasMore = true;
  String? _error;

  int? get _currentUserId => sl<UserRepository>().getCurrentUser()?.id;

  @override
  void initState() {
    super.initState();
    final currentChat = sl<ChatRepository>().getCurrentChat() ?? widget.chat;
    _chatId = currentChat.id;
    _entityKey =
        DeterminingContextService.getEntityKey() ??
        EntityKey(entityId: _chatId, entityType: EntityType.chat);
    _scrollController.addListener(_onScroll);
    _loadMore();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 300) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final cursor = _messages.isEmpty ? 0 : _messages.last.id ?? 0;
    final result = await sl<MessagePinRepository>().getPinned(
      chatId: _chatId,
      entityId: _entityKey.entityId,
      entityType: _entityKey.entityType,
      limit: _pageSize,
      lastIdMessage: cursor,
    );
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _error = failure.message;
        _loading = false;
      }),
      (messages) => setState(() {
        final ids = _messages.map((message) => message.id).toSet();
        _messages.addAll(messages.where((message) => ids.add(message.id)));
        _hasMore = messages.length >= _pageSize;
        _loading = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
    backgroundColor: CupertinoColors.transparent,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: AppColors.mainBackground,
            border: Border.all(color: AppColors.white.withValues(alpha: 0.12)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
                      child: SizedBox(
                        height: 40,
                        child: Center(
                          child: Text(
                            'Закреплённые сообщения',
                            style: AppText.highTextStyle,
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: _buildList()),
                  ],
                ),
                const CustomBackButton(positioned: 8),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildList() {
    if (_messages.isEmpty && _loading) {
      return const Center(child: CupertinoActivityIndicator());
    }
    if (_messages.isEmpty) {
      return Center(
        child: CupertinoButton(
          onPressed: _error == null ? null : _loadMore,
          child: Text(
            _error ?? 'Закреплённых сообщений пока нет',
            style: AppText.mediumTextStyle.copyWith(color: AppColors.greyple),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: _messages.length + (_hasMore || _error != null ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
          return Center(
            child: _error != null
                ? CupertinoButton(onPressed: _loadMore, child: Text(_error!))
                : const Padding(
                    padding: EdgeInsets.all(16),
                    child: CupertinoActivityIndicator(),
                  ),
          );
        }
        final message = _messages[index];
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.pop(context, message),
          child: Container(
            color: AppColors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: MessageItem(
              message: message,
              isMine: message.userId == _currentUserId,
              isRead: true,
              showSender: true,
              showAvatar: true,
              showTime: true,
              tailDirection: MessageTailDirection.none,
              hasMessageAbove: false,
              onStickerTap: widget.onStickerTap,
              onInviteMention: widget.onInviteMention,
              messageBloc: widget.messageBloc,
            ),
          ),
        );
      },
    );
  }
}
