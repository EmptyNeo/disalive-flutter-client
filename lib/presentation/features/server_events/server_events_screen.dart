import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/channel_server.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/models/server_event.dart';
import 'package:disalive/domain/models/ui/action_item.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/presentation/features/server_events/bloc/server_events_bloc.dart';
import 'package:disalive/presentation/features/server_events/server_event_details_screen.dart';
import 'package:disalive/presentation/features/server_events/server_event_form_screen.dart';
import 'package:disalive/presentation/features/server_events/widgets/server_event_card.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/widgets/action_bottom_sheet.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:disalive/presentation/widgets/modals/confirmation_modal.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ServerEventsScreen extends StatefulWidget {
  const ServerEventsScreen({
    super.key,
    required this.server,
    required this.voiceChannels,
    required this.bloc,
    this.initialCanManage = false,
    this.onJoinVoiceChannel,
  });

  final Server server;
  final List<ChannelServer> voiceChannels;
  final ServerEventsBloc bloc;
  final bool initialCanManage;
  final ValueChanged<ServerEvent>? onJoinVoiceChannel;

  static Future<void> open(
    BuildContext context, {
    required Server server,
    required List<ChannelServer> voiceChannels,
    required ServerEventsBloc bloc,
    bool initialCanManage = false,
    ValueChanged<ServerEvent>? onJoinVoiceChannel,
  }) {
    return SwipeToDismissRoute.push<void>(
      context,
      (_) => BlocProvider.value(
        value: bloc,
        child: ServerEventsScreen(
          server: server,
          voiceChannels: voiceChannels,
          bloc: bloc,
          initialCanManage: initialCanManage,
          onJoinVoiceChannel: onJoinVoiceChannel,
        ),
      ),
    );
  }

  @override
  State<ServerEventsScreen> createState() => _ServerEventsScreenState();
}

class _ServerEventsScreenState extends State<ServerEventsScreen> {
  final ScrollController _scrollController = ScrollController();

  int get _serverId => widget.server.id!;
  int? get _currentUserId => sl<UserRepository>().getCurrentUser()?.id;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    widget.bloc.add(LoadServerEvents(_serverId, refresh: true));
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 220) {
      widget.bloc.add(LoadMoreServerEvents(_serverId));
    }
  }

  bool _canManageEvent(ServerEventsState state, ServerEvent event) {
    if (state.canManage || widget.initialCanManage) return true;
    final userId = _currentUserId;
    return userId != null && userId == event.creatorId;
  }

  Future<void> _openCreateForm() async {
    await ServerEventFormScreen.open(
      context,
      server: widget.server,
      voiceChannels: widget.voiceChannels,
      bloc: widget.bloc,
    );
  }

  Future<void> _openEditForm(ServerEvent event) async {
    await ServerEventFormScreen.open(
      context,
      server: widget.server,
      voiceChannels: widget.voiceChannels,
      bloc: widget.bloc,
      initialEvent: event,
    );
  }

  void _joinVoiceFromScreen(ServerEvent event) {
    final handler = widget.onJoinVoiceChannel;
    if (handler == null) return;
    Navigator.of(context).pop();
    handler(event);
  }

  Future<void> _openEventDetails(
    ServerEventsState state,
    ServerEvent event,
  ) async {
    await ServerEventDetailsScreen.open(
      context,
      server: widget.server,
      initialEvent: event,
      voiceChannels: widget.voiceChannels,
      bloc: widget.bloc,
      canManage: _canManageEvent(state, event),
      onJoinVoiceChannel: widget.onJoinVoiceChannel != null
          ? _joinVoiceFromScreen
          : null,
    );
  }

  Future<void> _copyEventLink(ServerEvent event) async {
    await Clipboard.setData(ClipboardData(text: event.shareUrl));
    if (!mounted) return;
    CustomToast.open(
      context: context,
      icon: CupertinoIcons.checkmark_alt_circle_fill,
      color: AppColors.green,
      message: 'Ссылка скопирована',
    );
  }

  Future<void> _openEventMenu(ServerEvent event) async {
    final actions = <ActionItem>[
      if (event.isScheduled)
        ActionItem(
          icon: CupertinoIcons.play_fill,
          label: 'Начать событие',
          color: AppColors.green,
          onTap: () => widget.bloc.add(StartServerEvent(event.id)),
        ),
      if (event.isActive)
        ActionItem(
          icon: CupertinoIcons.stop_fill,
          label: 'Завершить событие',
          color: AppColors.accent,
          onTap: () => widget.bloc.add(EndServerEvent(event.id)),
        ),
      ActionItem(
        icon: CupertinoIcons.pencil,
        label: 'Редактировать',
        onTap: () => _openEditForm(event),
      ),
      ActionItem(
        icon: CupertinoIcons.xmark_circle,
        label: 'Отменить событие',
        isDestructive: true,
        onTap: () async {
          final confirmed = await showConfirmationDialog(
            context,
            title: 'Отменить мероприятие?',
            description:
                'Мероприятие «${event.title}» будет отменено и удалено из списка.',
            confirmText: 'Отменить событие',
            cancelText: 'Назад',
            isDestructive: true,
            icon: CupertinoIcons.calendar_badge_minus,
          );
          if (confirmed == true && mounted) {
            widget.bloc.add(CancelServerEvent(event.id));
          }
        },
      ),
    ];

    await ActionBottomSheet.show(
      context,
      title: event.title,
      actions: actions,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ServerEventsBloc, ServerEventsState>(
      listenWhen: (prev, curr) =>
          (curr.errorMessage != null &&
              curr.errorMessage != prev.errorMessage) ||
          (curr.actionMessage != null &&
              curr.actionMessage != prev.actionMessage),
      listener: (context, state) {
        if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
          CustomToast.open(context: context, message: state.errorMessage!);
        } else if (state.actionMessage != null &&
            state.actionMessage!.isNotEmpty) {
          CustomToast.open(
            context: context,
            icon: CupertinoIcons.checkmark_alt_circle_fill,
            color: AppColors.green,
            message: state.actionMessage!,
          );
        }
      },
      builder: (context, state) {
        final canCreate = state.canManage || widget.initialCanManage;
        final headerTitle = state.total > 0
            ? 'Мероприятия · ${state.total}'
            : 'Мероприятия';

        return CupertinoPageScaffold(
          backgroundColor: CupertinoColors.transparent,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: AppColors.mainBackground,
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.12),
                    width: 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    children: [
                      Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(56, 12, 16, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    headerTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.highTextStyle.copyWith(
                                      color: AppColors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (canCreate)
                                  GestureDetector(
                                    onTap: _openCreateForm,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.accent,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'Создать',
                                        style: AppText.lowTextStyle.copyWith(
                                          color: AppColors.onBlurple,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: _buildBody(state, canCreate),
                          ),
                        ],
                      ),
                      const CustomBackButton(positioned: 10),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(ServerEventsState state, bool canCreate) {
    if (state.isLoading && state.events.isEmpty) {
      return const Center(child: CupertinoActivityIndicator(radius: 13));
    }

    if (state.events.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.actionGrey,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  CupertinoIcons.calendar,
                  size: 30,
                  color: AppColors.iconGrey,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Нет предстоящих событий',
                textAlign: TextAlign.center,
                style: AppText.highTextStyle.copyWith(
                  color: AppColors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                canCreate
                    ? 'Запланируйте мероприятие для участников сервера — в голосовом канале или в другом месте.'
                    : 'Когда на сервере появятся мероприятия, они отобразятся здесь.',
                textAlign: TextAlign.center,
                style: AppText.mediumTextStyle.copyWith(
                  color: AppColors.greyple,
                  fontSize: 14,
                ),
              ),
              if (canCreate) ...[
                const SizedBox(height: 18),
                GestureDetector(
                  onTap: _openCreateForm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Создать мероприятие',
                      style: AppText.mediumTextStyle.copyWith(
                        color: AppColors.onBlurple,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return CustomScrollView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        CupertinoSliverRefreshControl(
          onRefresh: () async {
            widget.bloc.add(LoadServerEvents(_serverId, refresh: true));
          },
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          sliver: SliverList.separated(
            itemCount: state.events.length + (state.hasMore ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (index >= state.events.length) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: state.isLoadingMore
                        ? const CupertinoActivityIndicator()
                        : CupertinoButton(
                            onPressed: () => widget.bloc.add(
                              LoadMoreServerEvents(_serverId),
                            ),
                            child: const Text('Загрузить ещё'),
                          ),
                  ),
                );
              }

              final event = state.events[index];
              final canManage = _canManageEvent(state, event);
              return ServerEventCard(
                event: event,
                canManage: canManage,
                isTogglingInterest: state.togglingEventIds.contains(event.id),
                onTap: () => _openEventDetails(state, event),
                onToggleInterest: () =>
                    widget.bloc.add(ToggleEventInterest(event.id)),
                onCopyLink: () => _copyEventLink(event),
                onOpenMenu: canManage ? () => _openEventMenu(event) : null,
                onJoinVoiceChannel: widget.onJoinVoiceChannel != null
                    ? () => _joinVoiceFromScreen(event)
                    : null,
              );
            },
          ),
        ),
      ],
    );
  }
}
