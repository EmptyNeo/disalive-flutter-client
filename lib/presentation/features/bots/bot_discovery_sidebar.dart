import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/bot_category.dart';
import 'package:disalive/domain/enums/complaint_type.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/discover_bot.dart';
import 'package:disalive/domain/models/ui/action_item.dart';
import 'package:disalive/domain/repositories/chat_repository.dart';
import 'package:disalive/presentation/features/bots/add_bot_to_server_screen.dart';
import 'package:disalive/presentation/features/bots/bloc/bot_discovery_bloc.dart';
import 'package:disalive/presentation/features/chat/bloc/chat_bloc.dart';
import 'package:disalive/presentation/features/chat/chat_screen.dart';
import 'package:disalive/presentation/features/complaints/complaint_screen.dart';
import 'package:disalive/presentation/features/message/widgets/message_link_text.dart';
import 'package:disalive/presentation/features/profile/user_profile_screen.dart';
import 'package:disalive/presentation/utils/ui/color_service.dart';
import 'package:disalive/presentation/utils/ui/pluralize.dart';
import 'package:disalive/presentation/widgets/action_bottom_sheet.dart';
import 'package:disalive/presentation/widgets/error_state_view.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class BotDiscoverySidebar extends StatefulWidget {
  const BotDiscoverySidebar({
    super.key,
    required this.gridView,
    this.isReconnect = false,
    this.topTabs,
    this.bloc,
    this.onOpenProfile,
    this.onAddBot,
    this.onOpenChat,
  });

  final bool gridView;
  final bool isReconnect;
  final Widget? topTabs;
  final BotDiscoveryBloc? bloc;
  final ValueChanged<DiscoverBot>? onOpenProfile;
  final ValueChanged<DiscoverBot>? onAddBot;
  final ValueChanged<Chat>? onOpenChat;

  @override
  State<BotDiscoverySidebar> createState() => _BotDiscoverySidebarState();
}

class _BotDiscoverySidebarState extends State<BotDiscoverySidebar> {
  late final BotDiscoveryBloc _bloc;
  late final bool _ownsBloc;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    if (widget.bloc != null) {
      _bloc = widget.bloc!;
      _ownsBloc = false;
    } else {
      _bloc = sl<BotDiscoveryBloc>()..add(const LoadDiscoverBots());
      _ownsBloc = true;
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    if (_ownsBloc) _bloc.close();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _bloc.add(LoadDiscoverBots(query: value.trim()));
    });
  }

  void _openProfile(DiscoverBot bot) {
    if (widget.onOpenProfile != null) {
      widget.onOpenProfile!(bot);
      return;
    }
    if (bot.username.isEmpty) return;
    UserProfileScreen.open(
      context,
      username: bot.username,
      initialUser: bot.toInitialUser(),
    );
  }

  Future<void> _addBot(DiscoverBot bot) async {
    if (widget.onAddBot != null) {
      widget.onAddBot!(bot);
      return;
    }
    if (bot.username.isEmpty) return;
    final installedCount = await AddBotToServerScreen.open(
      context,
      botUsername: bot.username,
      botName: bot.displayName,
    );
    if (mounted && installedCount != null && installedCount > 0) {
      _bloc.add(UpdateBotServerCount(botId: bot.id, delta: installedCount));
    }
  }

  void _showBotActions(DiscoverBot bot) {
    ActionBottomSheet.show(
      context,
      title: bot.displayName,
      actions: [
        ActionItem(
          icon: CupertinoIcons.person_fill,
          label: 'Открыть профиль',
          onTap: () => _openProfile(bot),
        ),
        ActionItem(
          icon: CupertinoIcons.plus_circle,
          label: 'Добавить на сервер',
          onTap: () => _addBot(bot),
        ),
        ActionItem(
          icon: CupertinoIcons.flag,
          label: 'Пожаловаться на бота',
          isDestructive: true,
          onTap: () => ComplaintScreen.open(
            context,
            type: ComplaintType.bot,
            targetId: bot.id,
            targetName: bot.displayName,
          ),
        ),
      ],
    );
  }

  void _handleOpenedChat(Chat chat) {
    if (widget.onOpenChat != null) {
      widget.onOpenChat!(chat);
      return;
    }
    final cached = sl.isRegistered<ChatRepository>()
        ? sl<ChatRepository>().getCached()
        : const <Chat>[];
    final resolved =
        cached.where((item) => item.id == chat.id).firstOrNull ?? chat;
    try {
      context.read<ChatBloc>().add(GetChats());
    } catch (_) {
      // Optional refresh if ChatBloc is absent in isolated widget tests.
    }
    ChatScreen.open(context, resolved, widget.isReconnect);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BotDiscoveryBloc, BotDiscoveryState>(
      bloc: _bloc,
      listenWhen: (previous, current) =>
          previous.openedChat != current.openedChat ||
          previous.actionError != current.actionError,
      listener: (context, state) {
        if (state.actionError != null) {
          CustomToast.open(
            context: context,
            icon: CupertinoIcons.exclamationmark_circle,
            color: AppColors.errorRed,
            message: state.actionError!,
          );
          _bloc.add(const ClearBotDiscoveryFeedback());
        } else if (state.openedChat != null) {
          final chat = state.openedChat!;
          _bloc.add(const ClearBotDiscoveryFeedback());
          _handleOpenedChat(chat);
        }
      },
      builder: (context, state) => SafeArea(
        bottom: false,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(28)),
            border: Border.all(color: AppColors.white.withValues(alpha: 0.10)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.lightGrey.withValues(alpha: 0.72),
                AppColors.lightGrey.withValues(alpha: 0.55),
              ],
            ),
          ),
          clipBehavior: Clip.none,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(state),
              Container(
                height: 1,
                color: AppColors.white.withValues(alpha: 0.10),
              ),
              Expanded(child: _botList(state)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BotDiscoveryState state) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(18, 16, 0, 16),
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.only(topLeft: Radius.circular(28)),
      gradient: LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [AppColors.blurple, AppColors.darkHighlight],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.topTabs != null) ...[
          Padding(
            padding: const EdgeInsets.only(right: 18),
            child: widget.topTabs!,
          ),
          const SizedBox(height: 14),
        ],
        Padding(
          padding: const EdgeInsets.only(right: 18),
          child: Text(
            'Найдите что-нибудь, чем можно заняться вместе',
            style: AppText.highTextStyle.copyWith(
              color: AppColors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(right: 18, bottom: 14),
          child: CupertinoTextField(
            key: const ValueKey('public_bot_search'),
            controller: _searchController,
            onChanged: _onSearchChanged,
            placeholder: 'Поиск приложений...',
            prefix: const Padding(
              padding: EdgeInsets.only(left: 12),
              child: Icon(CupertinoIcons.search, size: 18),
            ),
            clearButtonMode: OverlayVisibilityMode.editing,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            style: TextStyle(color: AppColors.white),
            placeholderStyle: TextStyle(
              color: AppColors.white.withValues(alpha: 0.7),
            ),
            decoration: BoxDecoration(
              color: AppColors.mainBackground.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(9),
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            children: [
              _categoryChip(state.selectedCategory, null, 'Рекомендуемые'),
              for (final category in BotCategory.values)
                _categoryChip(state.selectedCategory, category, category.label),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _categoryChip(
    BotCategory? selectedCategory,
    BotCategory? category,
    String label,
  ) {
    final selected = category == selectedCategory;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: CupertinoButton(
        key: ValueKey('bot_category_${category?.value ?? 'all'}'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        minimumSize: Size.zero,
        color: selected
            ? AppColors.white
            : AppColors.mainBackground.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(6),
        onPressed: () {
          if (selectedCategory == category) return;
          _bloc.add(LoadDiscoverBots(category: category, updateCategory: true));
        },
        child: Text(
          label,
          style: AppText.lowTextStyle.copyWith(
            color: selected ? AppColors.dark : AppColors.white,
          ),
        ),
      ),
    );
  }

  Widget _botList(BotDiscoveryState state) => LayoutBuilder(
    builder: (context, constraints) {
      const padding = 12.0;
      const spacing = 10.0;
      final availableWidth = constraints.maxWidth - padding * 2;
      final maxColumns = ((availableWidth + spacing) / (100 + spacing))
          .floor()
          .clamp(1, 4);
      final columns = widget.gridView ? maxColumns.clamp(1, 2) : 1;
      final compact = columns > 1;

      Widget cardAt(int index) {
        final bot = state.bots[index];
        return _DiscoveryBotCard(
          bot: bot,
          compact: compact,
          openingChat: state.openingChatBotId == bot.id,
          onOpenProfile: () => _openProfile(bot),
          onAdd: () => _addBot(bot),
          onMessage: () => _bloc.add(OpenBotChat(bot)),
          onMore: () => _showBotActions(bot),
        );
      }

      return CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          CupertinoSliverRefreshControl(
            onRefresh: () async {
              _bloc.add(const LoadDiscoverBots(showLoading: false));
              await _bloc.stream.firstWhere((next) => !next.isLoading);
            },
          ),
          if (state.isLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CupertinoActivityIndicator()),
            )
          else if (state.error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorStateView(
                failure: state.error!,
                onRetry: () => _bloc.add(const LoadDiscoverBots()),
              ),
            )
          else if (state.bots.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'Приложения не найдены',
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.greyple,
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(padding, 14, padding, 100),
              sliver: compact
                  ? SliverList.builder(
                      key: ValueKey('public_bots_columns_$columns'),
                      itemCount: (state.bots.length + columns - 1) ~/ columns,
                      itemBuilder: (context, rowIndex) => Padding(
                        padding: const EdgeInsets.only(bottom: spacing),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var column = 0; column < columns; column++)
                              Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: column == columns - 1 ? 0 : spacing,
                                  ),
                                  child:
                                      rowIndex * columns + column <
                                          state.bots.length
                                      ? cardAt(rowIndex * columns + column)
                                      : const SizedBox.shrink(),
                                ),
                              ),
                          ],
                        ),
                      ),
                    )
                  : SliverList.builder(
                      key: ValueKey('public_bots_columns_$columns'),
                      itemCount: state.bots.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: spacing),
                        child: cardAt(index),
                      ),
                    ),
            ),
        ],
      );
    },
  );
}

class _DiscoveryBotCard extends StatelessWidget {
  const _DiscoveryBotCard({
    required this.bot,
    required this.compact,
    required this.openingChat,
    required this.onOpenProfile,
    required this.onAdd,
    required this.onMessage,
    required this.onMore,
  });

  final DiscoverBot bot;
  final bool compact;
  final bool openingChat;
  final VoidCallback onOpenProfile;
  final VoidCallback onAdd;
  final VoidCallback onMessage;
  final VoidCallback onMore;

  String? get _descriptionText {
    final description = bot.description?.trim();
    return description == null || description.isEmpty ? null : description;
  }

  bool get _hasBanner =>
      bot.bannerUrl != null ||
      (bot.bannerColor != null && bot.bannerColor!.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    if (!compact && _hasBanner) {
      return GestureDetector(onLongPress: onMore, child: _bannerCard());
    }
    return GestureDetector(
      onLongPress: onMore,
      child: Container(
      key: ValueKey('public_bot_${bot.id}'),
      padding: compact
          ? const EdgeInsets.fromLTRB(10, 10, 10, 8)
          : const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.mainBackground.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.10)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (compact) ...[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onOpenProfile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _avatar(),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _compactStatus(),
                            const SizedBox(height: 4),
                            _compactCount(AppColors.greyple, bot.serverCount),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _name(),
                ],
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(
              height: 29,
              child: _descriptionText == null
                  ? null
                  : _description(compact: true),
            ),
            const SizedBox(height: 8),
            _compactActions(),
          ] else ...[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onOpenProfile,
              child: Row(
                children: [
                  _avatar(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [_name(), const SizedBox(height: 4), _metaRow()],
                    ),
                  ),
                ],
              ),
            ),
            if (_descriptionText != null) ...[
              const SizedBox(height: 10),
              _description(compact: false),
            ],
            const SizedBox(height: 12),
            _statusRow(),
            const SizedBox(height: 14),
            _fullActions(),
          ],
        ],
      ),
    ),
    );
  }

  Widget _bannerCard() => Container(
    key: ValueKey('public_bot_${bot.id}'),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.mainBackground.withValues(alpha: 0.82),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.white.withValues(alpha: 0.10)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpenProfile,
          child: _bannerVisual(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onOpenProfile,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 44,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(left: 0, top: -20, child: _avatar()),
                        ],
                      ),
                    ),
                    _name(),
                    const SizedBox(height: 6),
                    _metaRow(),
                  ],
                ),
              ),
              if (_descriptionText != null) ...[
                const SizedBox(height: 8),
                _description(compact: false),
              ],
              const SizedBox(height: 10),
              _statusRow(),
              const SizedBox(height: 14),
              _fullActions(),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _bannerVisual() {
    final color = bot.bannerColor != null && bot.bannerColor!.trim().isNotEmpty
        ? ColorService.parseColor(bot.bannerColor)
        : AppColors.blurple.withValues(alpha: 0.35);
    final url = bot.bannerUrl;
    return SizedBox(
      height: 108,
      width: double.infinity,
      child: url == null
          ? ColoredBox(color: color)
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) => ColoredBox(color: color),
              errorWidget: (_, _, _) => ColoredBox(color: color),
            ),
    );
  }

  Widget _metaRow() => Wrap(
    spacing: 8,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.blurple.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          bot.category.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.white,
            fontSize: 11,
          ),
        ),
      ),
      if (bot.username.isNotEmpty)
        Text(
          '@${bot.username}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 12,
          ),
        ),
    ],
  );

  Widget _description({required bool compact}) => MessageLinkText(
    text: _descriptionText!,
    maxLines: compact ? 2 : 3,
    overflow: TextOverflow.ellipsis,
    emojiSize: compact ? 12 : 15,
    style: AppText.lowTextStyle.copyWith(
      color: AppColors.greyple,
      fontSize: compact ? 11 : 13,
      height: 1.3,
    ),
  );

  Widget _statusRow() => Wrap(
    spacing: 14,
    runSpacing: 6,
    children: [
      _count(
        bot.isOnline ? CupertinoColors.activeGreen : AppColors.greyple,
        bot.isOnline ? 'в сети' : 'не в сети',
      ),
      _count(AppColors.greyple, Pluralize.servers(bot.serverCount)),
    ],
  );

  Widget _fullActions() => Row(
    children: [
      Expanded(
        child: CupertinoButton(
          key: ValueKey('public_bot_message_${bot.id}'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          minimumSize: const Size(0, 38),
          color: AppColors.green,
          borderRadius: BorderRadius.circular(10),
          onPressed: openingChat ? null : onMessage,
          child: openingChat
              ? const CupertinoActivityIndicator(color: CupertinoColors.white)
              : Text(
                  'Написать',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.lowTextStyle.copyWith(
                    color: CupertinoColors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: CupertinoButton(
          key: ValueKey('public_bot_add_${bot.id}'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          minimumSize: const Size(0, 38),
          color: AppColors.blurple,
          borderRadius: BorderRadius.circular(10),
          onPressed: onAdd,
          child: Text(
            'Добавить',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.onBlurple,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Semantics(
        label: 'Профиль',
        button: true,
        child: CupertinoButton(
          key: ValueKey('public_bot_profile_${bot.id}'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(38, 38),
          color: AppColors.actionGrey,
          borderRadius: BorderRadius.circular(10),
          onPressed: onOpenProfile,
          child: Icon(
            CupertinoIcons.person_fill,
            size: 18,
            color: AppColors.white,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Semantics(
        label: 'Действия',
        button: true,
        child: CupertinoButton(
          key: ValueKey('public_bot_more_${bot.id}'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(38, 38),
          color: AppColors.actionGrey,
          borderRadius: BorderRadius.circular(10),
          onPressed: onMore,
          child: Icon(
            CupertinoIcons.ellipsis,
            size: 18,
            color: AppColors.white,
          ),
        ),
      ),
    ],
  );

  Widget _compactActions() => Row(
    children: [
      Expanded(
        child: Semantics(
          label: 'Написать',
          button: true,
          child: CupertinoButton(
            key: ValueKey('public_bot_message_${bot.id}'),
            padding: const EdgeInsets.symmetric(vertical: 5),
            minimumSize: const Size(0, 34),
            color: AppColors.green,
            borderRadius: BorderRadius.circular(8),
            onPressed: openingChat ? null : onMessage,
            child: openingChat
                ? const CupertinoActivityIndicator(
                    color: CupertinoColors.white,
                    radius: 8,
                  )
                : const Icon(
                    CupertinoIcons.chat_bubble_text_fill,
                    size: 17,
                    color: CupertinoColors.white,
                  ),
          ),
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Semantics(
          label: 'Добавить',
          button: true,
          child: CupertinoButton(
            key: ValueKey('public_bot_add_${bot.id}'),
            padding: const EdgeInsets.symmetric(vertical: 5),
            minimumSize: const Size(0, 34),
            color: AppColors.blurple,
            borderRadius: BorderRadius.circular(8),
            onPressed: onAdd,
            child: Icon(
              CupertinoIcons.plus,
              size: 18,
              color: AppColors.onBlurple,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _compactStatus() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: bot.isOnline
              ? CupertinoColors.activeGreen
              : AppColors.greyple,
          shape: BoxShape.circle,
        ),
      ),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          bot.isOnline ? 'в сети' : 'не в сети',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 11,
          ),
        ),
      ),
    ],
  );

  Widget _compactCount(Color color, int count) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          '$count',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 11,
          ),
        ),
      ),
    ],
  );

  Widget _name() => Text(
    bot.displayName,
    maxLines: compact ? 1 : 2,
    overflow: TextOverflow.ellipsis,
    style: AppText.highTextStyle.copyWith(
      color: AppColors.white,
      fontSize: compact ? 15 : null,
    ),
  );

  Widget _avatar() {
    final name = bot.displayName.trim();
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final url = bot.avatarUrl;
    final size = compact ? 42.0 : 52.0;
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: AppColors.blurple,
      child: Text(
        initial,
        style: TextStyle(
          color: AppColors.onBlurple,
          fontSize: compact ? 19 : 23,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: url == null
          ? fallback
          : CachedNetworkImage(
              imageUrl: url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => fallback,
            ),
    );
  }

  Widget _count(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.lowTextStyle.copyWith(color: AppColors.greyple),
        ),
      ),
    ],
  );
}
