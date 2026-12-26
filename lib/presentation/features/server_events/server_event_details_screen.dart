import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/channel_server.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/models/server_event.dart';
import 'package:disalive/domain/models/ui/action_item.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/repositories/server_event_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/presentation/features/message/widgets/message_link_text.dart';
import 'package:disalive/presentation/features/profile/user_profile_screen.dart';
import 'package:disalive/presentation/features/server_events/bloc/server_events_bloc.dart';
import 'package:disalive/presentation/features/server_events/server_event_form_screen.dart';
import 'package:disalive/presentation/features/server_events/widgets/server_event_date_formatter.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/widgets/action_bottom_sheet.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:disalive/presentation/widgets/modals/confirmation_modal.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ServerEventDetailsScreen extends StatefulWidget {
  const ServerEventDetailsScreen({
    super.key,
    required this.server,
    required this.initialEvent,
    required this.voiceChannels,
    required this.bloc,
    this.canManage = false,
    this.onJoinVoiceChannel,
  });

  final Server server;
  final ServerEvent initialEvent;
  final List<ChannelServer> voiceChannels;
  final ServerEventsBloc bloc;
  final bool canManage;
  final ValueChanged<ServerEvent>? onJoinVoiceChannel;

  static Future<void> open(
    BuildContext context, {
    required Server server,
    required ServerEvent initialEvent,
    required List<ChannelServer> voiceChannels,
    required ServerEventsBloc bloc,
    bool canManage = false,
    ValueChanged<ServerEvent>? onJoinVoiceChannel,
  }) {
    return SwipeToDismissRoute.push<void>(
      context,
      (_) => BlocProvider.value(
        value: bloc,
        child: ServerEventDetailsScreen(
          server: server,
          initialEvent: initialEvent,
          voiceChannels: voiceChannels,
          bloc: bloc,
          canManage: canManage,
          onJoinVoiceChannel: onJoinVoiceChannel,
        ),
      ),
    );
  }

  @override
  State<ServerEventDetailsScreen> createState() =>
      _ServerEventDetailsScreenState();
}

class _ServerEventDetailsScreenState extends State<ServerEventDetailsScreen> {
  final ServerEventRepository _repository = sl<ServerEventRepository>();
  final ScrollController _interestedScrollController = ScrollController();

  late ServerEvent _event;
  late bool _canManage;
  int _selectedTab = 0;

  List<UserModel> _interestedUsers = const [];
  int _interestedTotal = 0;
  int _interestedPage = 1;
  bool _interestedHasMore = false;
  bool _loadingInterested = false;
  bool _loadingMoreInterested = false;
  bool _interestedLoadedOnce = false;
  String? _interestedError;

  bool get _canManageCurrentEvent {
    if (_canManage) return true;
    final currentUserId = sl<UserRepository>().getCurrentUser()?.id;
    return currentUserId != null && currentUserId == _event.creatorId;
  }

  @override
  void initState() {
    super.initState();
    _event = widget.initialEvent;
    _canManage = widget.canManage;
    _interestedTotal = widget.initialEvent.interestedCount;
    _interestedScrollController.addListener(_onInterestedScroll);
    unawaited(_refreshEventDetails());
  }

  @override
  void dispose() {
    _interestedScrollController.dispose();
    super.dispose();
  }

  Future<void> _refreshEventDetails() async {
    final result = await _repository.get(_event.id);
    if (!mounted) return;
    result.fold((_) {}, (details) {
      setState(() {
        _event = details.event;
        _canManage = details.canManage || _canManage;
        _interestedTotal = details.event.interestedCount;
      });
    });
  }

  Future<void> _loadInterested({bool refresh = false}) async {
    if (_loadingInterested) return;
    setState(() {
      _loadingInterested = true;
      _interestedError = null;
      if (refresh) {
        _interestedPage = 1;
      }
    });

    final result = await _repository.getInterested(
      eventId: _event.id,
      page: 1,
      limit: 20,
    );
    if (!mounted) return;

    result.fold(
      (failure) {
        setState(() {
          _loadingInterested = false;
          _interestedError = failure.message;
        });
      },
      (pageData) {
        setState(() {
          _interestedUsers = pageData.users;
          _interestedTotal = pageData.total;
          _interestedPage = pageData.page;
          _interestedHasMore = pageData.hasMore;
          _loadingInterested = false;
          _interestedLoadedOnce = true;
        });
      },
    );
  }

  Future<void> _loadMoreInterested() async {
    if (_loadingInterested || _loadingMoreInterested || !_interestedHasMore) {
      return;
    }
    setState(() => _loadingMoreInterested = true);

    final result = await _repository.getInterested(
      eventId: _event.id,
      page: _interestedPage + 1,
      limit: 20,
    );
    if (!mounted) return;

    result.fold(
      (failure) {
        setState(() => _loadingMoreInterested = false);
        CustomToast.open(context: context, message: failure.message);
      },
      (pageData) {
        final merged = List<UserModel>.from(_interestedUsers);
        final existingIds = merged.map((u) => u.id).whereType<int>().toSet();
        for (final user in pageData.users) {
          if (user.id == null || existingIds.add(user.id!)) {
            merged.add(user);
          }
        }
        setState(() {
          _interestedUsers = merged;
          _interestedTotal = pageData.total;
          _interestedPage = pageData.page;
          _interestedHasMore = pageData.hasMore;
          _loadingMoreInterested = false;
        });
      },
    );
  }

  void _onInterestedScroll() {
    if (!_interestedScrollController.hasClients) return;
    final position = _interestedScrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      unawaited(_loadMoreInterested());
    }
  }

  void _onTabChanged(int index) {
    setState(() => _selectedTab = index);
    if (index == 1 && !_interestedLoadedOnce && !_loadingInterested) {
      unawaited(_loadInterested());
    }
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: _event.shareUrl));
    if (!mounted) return;
    CustomToast.open(
      context: context,
      icon: CupertinoIcons.checkmark_alt_circle_fill,
      color: AppColors.green,
      message: 'Ссылка скопирована',
    );
  }

  Future<void> _openManagementMenu() async {
    final actions = <ActionItem>[
      if (_event.isScheduled)
        ActionItem(
          icon: CupertinoIcons.play_fill,
          label: 'Начать событие',
          color: AppColors.green,
          onTap: () => widget.bloc.add(StartServerEvent(_event.id)),
        ),
      if (_event.isActive)
        ActionItem(
          icon: CupertinoIcons.stop_fill,
          label: 'Завершить событие',
          color: AppColors.accent,
          onTap: () => widget.bloc.add(EndServerEvent(_event.id)),
        ),
      ActionItem(
        icon: CupertinoIcons.pencil,
        label: 'Редактировать',
        onTap: () async {
          final updated = await ServerEventFormScreen.open(
            context,
            server: widget.server,
            voiceChannels: widget.voiceChannels,
            bloc: widget.bloc,
            initialEvent: _event,
          );
          if (updated != null && mounted) {
            setState(() => _event = updated);
          }
        },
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
                'Мероприятие «${_event.title}» будет отменено и скрыто из списка.',
            confirmText: 'Отменить событие',
            cancelText: 'Назад',
            isDestructive: true,
            icon: CupertinoIcons.calendar_badge_minus,
          );
          if (confirmed == true && mounted) {
            widget.bloc.add(CancelServerEvent(_event.id));
            Navigator.of(context).pop();
          }
        },
      ),
    ];

    await ActionBottomSheet.show(
      context,
      title: _event.title,
      actions: actions,
    );
  }

  void _openUserProfile(UserModel user) {
    final username = user.username?.trim();
    if (username == null || username.isEmpty) return;
    UserProfileScreen.open(
      context,
      username: username,
      initialUser: user,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ServerEventsBloc, ServerEventsState>(
      listener: (context, state) {
        final match = state.events.where((e) => e.id == _event.id).firstOrNull;
        if (match != null && match != _event) {
          final interestChanged = match.isInterested != _event.isInterested;
          setState(() {
            _event = match;
            _interestedTotal = match.interestedCount;
          });
          if (interestChanged && _interestedLoadedOnce) {
            unawaited(_loadInterested(refresh: true));
          }
        }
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
        final isToggling = state.togglingEventIds.contains(_event.id);
        final showJoinOverlay =
            _event.isActive &&
            _event.isVoice &&
            widget.onJoinVoiceChannel != null;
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
                            padding: const EdgeInsets.fromLTRB(56, 12, 14, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Мероприятие',
                                    style: AppText.highTextStyle.copyWith(
                                      color: AppColors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                CupertinoButton(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(34, 34),
                                  onPressed: _copyLink,
                                  child: Icon(
                                    CupertinoIcons.link,
                                    color: AppColors.iconGrey,
                                    size: 20,
                                  ),
                                ),
                                if (_canManageCurrentEvent)
                                  CupertinoButton(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(34, 34),
                                    onPressed: _openManagementMenu,
                                    child: Icon(
                                      CupertinoIcons.ellipsis,
                                      color: AppColors.iconGrey,
                                      size: 20,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: SizedBox(
                              width: double.infinity,
                              child: CupertinoSlidingSegmentedControl<int>(
                                groupValue: _selectedTab,
                                backgroundColor: AppColors.actionGrey,
                                thumbColor: AppColors.lightGrey,
                                children: {
                                  0: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      'Сведения о событии',
                                      style: AppText.lowTextStyle.copyWith(
                                        color: _selectedTab == 0
                                            ? AppColors.white
                                            : AppColors.greyple,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  1: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      'Интересуются: $_interestedTotal',
                                      style: AppText.lowTextStyle.copyWith(
                                        color: _selectedTab == 1
                                            ? AppColors.white
                                            : AppColors.greyple,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                },
                                onValueChanged: (value) {
                                  if (value != null) _onTabChanged(value);
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Expanded(
                            child: _selectedTab == 0
                                ? _buildDetailsTab(
                                    isToggling,
                                    hasJoinOverlay: showJoinOverlay,
                                  )
                                : _buildInterestedTab(
                                    hasJoinOverlay: showJoinOverlay,
                                  ),
                          ),
                        ],
                      ),
                      if (showJoinOverlay)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _buildJoinVoiceOverlay(),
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

  Widget _buildJoinVoiceOverlay() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: GestureDetector(
        onTap: () {
          Navigator.of(context).pop();
          widget.onJoinVoiceChannel!.call(_event);
        },
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.green,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Text(
                'Перейти',
                style: TextStyle(
                  color: CupertinoColors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(width: 6),
              Icon(
                CupertinoIcons.arrow_right,
                size: 16,
                color: CupertinoColors.white,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsTab(bool isToggling, {bool hasJoinOverlay = false}) {
    final creator = _event.creator;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, hasJoinOverlay ? 92 : 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_event.coverPath != null && _event.coverPath!.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 350 / 140,
                child: CachedNetworkImage(
                  imageUrl: _event.coverPath!,
                  fit: BoxFit.cover,
                  width: double.infinity,
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              if (_event.isActive) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.green.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.green.withValues(alpha: 0.55),
                    ),
                  ),
                  child: const Text(
                    'ИДЁТ СЕЙЧАС',
                    style: TextStyle(
                      color: AppColors.green,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  ServerEventDateFormatter.formatRange(
                    _event.startsAt,
                    _event.endsAt,
                  ),
                  style: AppText.lowTextStyle.copyWith(
                    color: _event.isActive
                        ? AppColors.green
                        : AppColors.accent,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: EmojiTextParser.parse(
                _event.title,
                emojiSize: 22,
                animateEmoji: false,
              ),
            ),
            style: AppText.highTextStyle.copyWith(
              color: AppColors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          _InfoCard(
            children: [
              _InfoRow(
                icon: _event.isVoice
                    ? CupertinoIcons.mic_fill
                    : CupertinoIcons.location_solid,
                label: _event.isVoice ? 'Голосовой канал' : 'Место проведения',
                valueWidget: Text.rich(
                  TextSpan(
                    children: EmojiTextParser.parse(
                      _event.locationDisplay,
                      emojiSize: 15,
                      animateEmoji: false,
                    ),
                  ),
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_event.isRecurring) ...[
                _divider(),
                _InfoRow(
                  icon: CupertinoIcons.repeat,
                  label: 'Повторение',
                  value: _event.recurrence.label,
                ),
              ],
              if (creator != null) ...[
                _divider(),
                GestureDetector(
                  onTap: () => _openUserProfile(creator),
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: [
                      BuildAvatar(
                        url: creator.pathImage,
                        wh: 32,
                        size: 14,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Организатор',
                              style: AppText.lowTextStyle.copyWith(
                                color: AppColors.greyple,
                                fontSize: 11.5,
                              ),
                            ),
                            Text(
                              creator.displayName ?? creator.username ?? '',
                              style: AppText.mediumTextStyle.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        CupertinoIcons.chevron_right,
                        size: 15,
                        color: AppColors.iconGrey,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (_event.description != null &&
              _event.description!.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'ОПИСАНИЕ',
              style: AppText.lowTextStyle.copyWith(
                color: AppColors.greyple,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.divider.withValues(alpha: 0.6),
                ),
              ),
              child: MessageLinkText(
                text: _event.description!.trim(),
                style: AppText.mediumTextStyle.copyWith(
                  color: AppColors.white,
                  fontSize: 14.5,
                  height: 1.45,
                ),
                emojiSize: 16,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: isToggling
                      ? null
                      : () => widget.bloc.add(ToggleEventInterest(_event.id)),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 44,
                    decoration: BoxDecoration(
                      color: _event.isInterested
                          ? AppColors.green.withValues(alpha: 0.2)
                          : AppColors.accent,
                      borderRadius: BorderRadius.circular(14),
                      border: _event.isInterested
                          ? Border.all(
                              color: AppColors.green.withValues(alpha: 0.65),
                            )
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isToggling)
                          CupertinoActivityIndicator(
                            color: _event.isInterested
                                ? AppColors.green
                                : CupertinoColors.white,
                          )
                        else
                          Icon(
                            _event.isInterested
                                ? CupertinoIcons.bell_fill
                                : CupertinoIcons.bell,
                            size: 17,
                            color: _event.isInterested
                                ? AppColors.green
                                : AppColors.onBlurple,
                          ),
                        const SizedBox(width: 8),
                        Text(
                          'Интересно',
                          style: AppText.mediumTextStyle.copyWith(
                            color: _event.isInterested
                                ? AppColors.green
                                : AppColors.onBlurple,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: _copyLink,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: AppColors.actionGrey,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.link,
                        size: 17,
                        color: AppColors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Ссылка',
                        style: AppText.mediumTextStyle.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInterestedTab({bool hasJoinOverlay = false}) {
    if (_loadingInterested && _interestedUsers.isEmpty) {
      return const Center(child: CupertinoActivityIndicator(radius: 13));
    }

    if (_interestedError != null && _interestedUsers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _interestedError!,
                textAlign: TextAlign.center,
                style: AppText.mediumTextStyle.copyWith(
                  color: AppColors.greyple,
                ),
              ),
              const SizedBox(height: 12),
              CupertinoButton(
                onPressed: () => _loadInterested(refresh: true),
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    }

    if (_interestedUsers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.person_2,
                size: 40,
                color: AppColors.iconGrey,
              ),
              const SizedBox(height: 10),
              Text(
                'Пока никто не отметился',
                style: AppText.mediumTextStyle.copyWith(
                  color: AppColors.greyple,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      controller: _interestedScrollController,
      padding: EdgeInsets.fromLTRB(16, 4, 16, hasJoinOverlay ? 92 : 24),
      itemCount: _interestedUsers.length + (_interestedHasMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index >= _interestedUsers.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: _loadingMoreInterested
                  ? const CupertinoActivityIndicator()
                  : CupertinoButton(
                      onPressed: _loadMoreInterested,
                      child: const Text('Загрузить ещё'),
                    ),
            ),
          );
        }

        final user = _interestedUsers[index];
        return _InterestedUserRow(
          user: user,
          onTap: () => _openUserProfile(user),
        );
      },
    );
  }

  Widget _divider() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Container(
      height: 1,
      color: AppColors.divider.withValues(alpha: 0.5),
    ),
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.lightGrey,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    this.value,
    this.valueWidget,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 16, color: AppColors.accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppText.lowTextStyle.copyWith(
                  color: AppColors.greyple,
                  fontSize: 11.5,
                ),
              ),
              valueWidget ??
                  Text(
                    value ?? '',
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InterestedUserRow extends StatelessWidget {
  const _InterestedUserRow({
    required this.user,
    required this.onTap,
  });

  final UserModel user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final displayName = (user.displayName?.trim().isNotEmpty == true)
        ? user.displayName!.trim()
        : (user.username ?? 'Пользователь');
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.lightGrey,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.divider.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            BuildAvatar(
              url: user.pathImage,
              status: user.status,
              wh: 38,
              size: 16,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (user.username != null && user.username!.isNotEmpty)
                    Text(
                      '@${user.username}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.lowTextStyle.copyWith(
                        color: AppColors.greyple,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              CupertinoIcons.chevron_right,
              size: 15,
              color: AppColors.iconGrey,
            ),
          ],
        ),
      ),
    );
  }
}
