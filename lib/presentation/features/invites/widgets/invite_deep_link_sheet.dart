import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/models/invite_data.dart';
import 'package:disalive/domain/repositories/invite_repository.dart';
import 'package:disalive/presentation/features/calls/bloc/call_bloc.dart';
import 'package:disalive/presentation/features/chat/bloc/chat_bloc.dart';
import 'package:disalive/presentation/features/chat_server/bloc/chat_server_bloc.dart';
import 'package:disalive/presentation/features/emojis/bloc/preferred_emojis_bloc.dart';
import 'package:disalive/presentation/features/gifs/bloc/gif_bloc.dart';
import 'package:disalive/presentation/features/home/home_screen.dart';
import 'package:disalive/presentation/features/invites/bloc/invites_bloc.dart';
import 'package:disalive/presentation/features/media_stats/bloc/media_stats_bloc.dart';
import 'package:disalive/presentation/features/members/bloc/members_bloc.dart';
import 'package:disalive/presentation/features/message/bloc/message_bloc.dart';
import 'package:disalive/presentation/features/message/widgets/invite_message_card.dart';
import 'package:disalive/presentation/features/reactions/bloc/preferred_reactions_bloc.dart';
import 'package:disalive/presentation/features/server/bloc/servers_bloc.dart';
import 'package:disalive/presentation/features/stickers/bloc/stickers_pack_bloc.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class InviteDeepLinkSheet extends StatefulWidget {
  const InviteDeepLinkSheet({
    super.key,
    required this.code,
    this.inviteRepository,
  });

  final String code;
  final InviteRepository? inviteRepository;

  static Future<void> show(
    BuildContext context, {
    required String code,
    InviteRepository? inviteRepository,
  }) {
    final scope = HomeScreen.scopeContext ?? context;
    final providers = <BlocProvider<dynamic>>[];
    void addIfPresent<T extends StateStreamableSource<Object?>>() {
      try {
        final bloc = scope.read<T>();
        providers.add(BlocProvider<T>.value(value: bloc));
      } catch (_) {}
    }

    addIfPresent<InvitesBloc>();
    addIfPresent<ServersBloc>();
    addIfPresent<ChatBloc>();
    addIfPresent<MessageBloc>();
    addIfPresent<ChatServerBloc>();
    addIfPresent<MembersBloc>();
    addIfPresent<GifBloc>();
    addIfPresent<StickersPackBloc>();
    addIfPresent<PreferredReactionsBloc>();
    addIfPresent<PreferredEmojisBloc>();
    addIfPresent<MediaStatsBloc>();
    addIfPresent<CallBloc>();

    return showCupertinoModalPopup<void>(
      context: context,
      builder: (_) {
        final sheet = InviteDeepLinkSheet(
          code: code,
          inviteRepository: inviteRepository,
        );
        if (providers.isEmpty) return sheet;
        return MultiBlocProvider(providers: providers, child: sheet);
      },
    );
  }

  static InviteData inviteDataFromDetails(InviteDetails details, String code) {
    final base = details.invite;
    final server = details.server;
    final chat = details.chat;
    return InviteData(
      id: base.id,
      entityId: base.entityId ?? server?.id ?? chat?.id,
      entityType:
          base.entityType ??
          (chat != null ? EntityType.chat.value : EntityType.server.value),
      callEntity: base.callEntity,
      targetChatId: base.targetChatId,
      targetChatName: base.targetChatName ?? details.targetChatName,
      fkCreator: base.fkCreator,
      code: base.code ?? code,
      name: base.name ?? server?.name ?? chat?.name,
      pathAvatar: base.pathAvatar ?? server?.pathAvatar ?? chat?.pathImage,
      memberCount: base.memberCount ?? server?.memberCount ?? chat?.memberCount,
      onlineMemberCount: base.onlineMemberCount ?? server?.onlineMemberCount,
      revoked: base.revoked,
      expiresAt: base.expiresAt,
      maxInvite: base.maxInvite,
      currentCountInvite: base.currentCountInvite,
      createdAt: base.createdAt,
      user: base.user,
    );
  }

  @override
  State<InviteDeepLinkSheet> createState() => _InviteDeepLinkSheetState();
}

class _InviteDeepLinkSheetState extends State<InviteDeepLinkSheet> {
  bool _loading = true;
  InviteData? _invite;
  String? _error;

  InviteRepository get _repository =>
      widget.inviteRepository ?? sl<InviteRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _repository.getByCode(widget.code);
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
      (details) => setState(() {
        _loading = false;
        _invite = InviteDeepLinkSheet.inviteDataFromDetails(
          details,
          widget.code,
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(24),
        topRight: Radius.circular(24),
      ),
      child: ColoredBox(
        color: AppColors.glassPanelBottom,
        child: SizedBox(
          width: MediaQuery.sizeOf(context).width,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Приглашение',
                          style: AppText.highTextStyle.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.of(context).maybePop(),
                        child: Icon(
                          CupertinoIcons.xmark_circle_fill,
                          color: AppColors.iconGrey,
                          size: 26,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: CupertinoActivityIndicator(),
                    )
                  else if (_error != null || _invite == null)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error ?? 'Приглашение не найдено',
                          textAlign: TextAlign.center,
                          style: AppText.mediumTextStyle.copyWith(
                            color: AppColors.greyple,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: CupertinoButton(
                            color: AppColors.actionGrey,
                            borderRadius: BorderRadius.circular(12),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            onPressed: () => Navigator.of(context).maybePop(),
                            child: Text(
                              'Закрыть',
                              style: AppText.mediumTextStyle.copyWith(
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    InviteMessageCard(invite: _invite!, code: widget.code),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
