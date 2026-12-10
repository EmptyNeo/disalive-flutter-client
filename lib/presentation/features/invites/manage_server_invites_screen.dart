import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/models/invite_data.dart';
import 'package:disalive/domain/models/permissions.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/presentation/features/invites/bloc/invites_bloc.dart';
import 'package:disalive/presentation/features/invites/widgets/server_invite_item.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_screen_shell.dart';
import 'package:disalive/presentation/features/server/bloc/servers_bloc.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/utils/app_clipboard.dart';
import 'package:disalive/presentation/widgets/modals/confirmation_modal.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final RegExp _vanityCodePattern = RegExp(
  r'^[a-zA-Z0-9][a-zA-Z0-9_-]{1,30}[a-zA-Z0-9]$',
);

class ManageServerInvitesScreen extends StatefulWidget {
  const ManageServerInvitesScreen({
    super.key,
    required this.server,
    this.entityType = EntityType.server,
    this.serverRepository,
  });

  final Server server;
  final EntityType entityType;
  final ServerRepository? serverRepository;

  static Future<void> open(BuildContext context, {required Server server}) {
    final invitesBloc = context.read<InvitesBloc>();
    ServersBloc? serversBloc;
    try {
      serversBloc = context.read<ServersBloc>();
    } catch (_) {
      serversBloc = null;
    }
    return SwipeToDismissRoute.push(
      context,
      (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: invitesBloc),
          if (serversBloc != null) BlocProvider.value(value: serversBloc),
        ],
        child: ManageServerInvitesScreen(
          server: server,
          entityType: EntityType.server,
        ),
      ),
    );
  }

  @override
  State<ManageServerInvitesScreen> createState() =>
      _ManageServerInvitesScreenState();
}

class _ManageServerInvitesScreenState extends State<ManageServerInvitesScreen> {
  late final TextEditingController _vanityController;
  int? _revokingId;
  String? _savedVanityCode;
  bool _savingVanity = false;
  String? _vanityError;

  ServerRepository? get _serverRepository {
    if (widget.serverRepository != null) return widget.serverRepository;
    return sl.isRegistered<ServerRepository>() ? sl<ServerRepository>() : null;
  }

  bool get _isServerEntity => widget.entityType == EntityType.server;

  bool get _canManageVanity =>
      _isServerEntity &&
      (widget.server.isServerOwner ||
          widget.server.hasPermission(ServerPermissions.manageServer));

  String get _hostLabel {
    final host = Uri.tryParse(Domain.imageDomain)?.host;
    return host != null && host.isNotEmpty ? host : 'disalive.ru';
  }

  String? get _shortUrl {
    final code = _savedVanityCode;
    if (code == null || code.isEmpty) return null;
    return Uri.parse(Domain.imageDomain).resolve(code).toString();
  }

  @override
  void initState() {
    super.initState();
    final cachedVanity = widget.server.id == null
        ? null
        : _serverRepository?.getByIdCached(widget.server.id!)?.vanityCode;
    _savedVanityCode = widget.server.vanityCode ?? cachedVanity;
    _vanityController = TextEditingController(text: _savedVanityCode ?? '');
    context.read<InvitesBloc>().add(LoadServerInvites(widget.server.id!));
  }

  @override
  void dispose() {
    _vanityController.dispose();
    super.dispose();
  }

  Future<void> _saveVanityCode() async {
    final serverId = widget.server.id;
    final repo = _serverRepository;
    if (serverId == null || repo == null || _savingVanity || !_canManageVanity) {
      return;
    }

    final trimmed = _vanityController.text.trim();
    if (trimmed.isNotEmpty && !_vanityCodePattern.hasMatch(trimmed)) {
      setState(() {
        _vanityError =
            'От 3 до 32 символов: латинские буквы, цифры, дефис или подчёркивание (начинаться и заканчиваться буквой или цифрой)';
      });
      return;
    }

    setState(() {
      _savingVanity = true;
      _vanityError = null;
    });

    final result = await repo.updateVanityCode(
      serverId,
      trimmed.isEmpty ? null : trimmed,
    );
    if (!mounted) return;

    result.fold(
      (failure) => setState(() {
        _savingVanity = false;
        _vanityError = failure.message;
      }),
      (vanity) {
        setState(() {
          _savingVanity = false;
          _vanityError = null;
          _savedVanityCode = vanity.vanityCode;
          _vanityController.text = vanity.vanityCode ?? '';
        });
        try {
          context.read<ServersBloc>().add(const GetServers());
        } catch (_) {
          // Optional refresh when ServersBloc is not provided in isolated tests.
        }
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.checkmark_alt,
          color: AppColors.green,
          message: vanity.vanityCode != null
              ? 'Персональная ссылка сохранена'
              : 'Персональная ссылка удалена',
        );
      },
    );
  }

  void _copyVanityUrl() {
    final url = _shortUrl;
    if (url == null) return;
    AppClipboard.copyText(context, url);
  }

  Future<void> _revoke(InviteData invite) async {
    final id = invite.id;
    if (id == null || _revokingId != null) return;
    final confirmed = await showConfirmationDialog(
      context,
      title: 'Отозвать приглашение?',
      description: 'Ссылка с кодом ${invite.code ?? '—'} перестанет работать.',
      confirmText: 'Отозвать',
      isDestructive: true,
      icon: CupertinoIcons.xmark_circle,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _revokingId = id);
    final bloc = context.read<InvitesBloc>();
    bloc.add(RevokeInvite(id));
    final result = await bloc.stream.firstWhere(
      (state) =>
          (state.lastCompleted == InviteOperation.revoke &&
              state.revokedId == id) ||
          state.failureFor(InviteOperation.revoke) != null,
    );
    if (!mounted) return;
    setState(() => _revokingId = null);
    final failure = result.failureFor(InviteOperation.revoke);
    if (failure != null) {
      CustomToast.open(context: context, message: failure.message);
    }
  }

  Widget _codePill(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: AppColors.mainBackground.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: AppText.lowTextStyle.copyWith(
        color: AppColors.white,
        fontFamily: 'monospace',
        fontSize: 12,
      ),
    ),
  );

  Widget _buildVanitySection() {
    if (!_isServerEntity) return const SizedBox.shrink();
    if (!_canManageVanity && (_savedVanityCode == null || _savedVanityCode!.isEmpty)) {
      return const SizedBox.shrink();
    }

    final host = _hostLabel;
    final canCopy = _shortUrl != null;

    return Container(
      key: const ValueKey('server_vanity_section'),
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.lightGrey,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Персональная ссылка-приглашение',
            style: AppText.mediumTextStyle.copyWith(
              color: AppColors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              style: AppText.lowTextStyle.copyWith(
                color: AppColors.greyple,
                height: 1.4,
              ),
              children: [
                const TextSpan(text: 'Переход по '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: _codePill('$host/имя'),
                ),
                const TextSpan(text: ' автоматически перенаправит на '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: _codePill('$host/invite/имя'),
                ),
                const TextSpan(text: '.'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.mainBackground.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _vanityError != null
                    ? AppColors.errorRed
                    : AppColors.white.withValues(alpha: 0.10),
              ),
            ),
            child: Row(
              children: [
                Text(
                  '$host/',
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.greyple,
                  ),
                ),
                Expanded(
                  child: CupertinoTextField(
                    key: const ValueKey('server_vanity_input'),
                    controller: _vanityController,
                    enabled: _canManageVanity && !_savingVanity,
                    placeholder: 'my-server',
                    placeholderStyle: AppText.mediumTextStyle.copyWith(
                      color: AppColors.greyple.withValues(alpha: 0.65),
                    ),
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: null,
                    autocorrect: false,
                    maxLength: 32,
                    onChanged: (_) {
                      if (_vanityError != null) {
                        setState(() => _vanityError = null);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          if (_vanityError != null) ...[
            const SizedBox(height: 6),
            Text(
              _vanityError!,
              key: const ValueKey('server_vanity_error'),
              style: AppText.lowTextStyle.copyWith(color: AppColors.errorRed),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: CupertinoButton(
                  key: const ValueKey('server_vanity_copy'),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  minimumSize: const Size(0, 38),
                  color: AppColors.actionGrey,
                  borderRadius: BorderRadius.circular(10),
                  onPressed: canCopy ? _copyVanityUrl : null,
                  child: Text(
                    'Копировать',
                    style: AppText.lowTextStyle.copyWith(
                      color: canCopy
                          ? AppColors.white
                          : AppColors.white.withValues(alpha: 0.4),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (_canManageVanity) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: CupertinoButton(
                    key: const ValueKey('server_vanity_save'),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    minimumSize: const Size(0, 38),
                    color: AppColors.blurple,
                    borderRadius: BorderRadius.circular(10),
                    onPressed: _savingVanity ? null : _saveVanityCode,
                    child: _savingVanity
                        ? const CupertinoActivityIndicator(
                            color: CupertinoColors.white,
                          )
                        : Text(
                            'Сохранить',
                            style: AppText.lowTextStyle.copyWith(
                              color: AppColors.onBlurple,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ],
            ],
          ),
          if (_canManageVanity) ...[
            const SizedBox(height: 10),
            Text(
              'От 3 до 32 символов: латинские буквы, цифры, дефис или подчёркивание. Оставьте поле пустым и сохраните, чтобы удалить ссылку.',
              style: AppText.lowTextStyle.copyWith(
                color: AppColors.greyple,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContent(InvitesState state) {
    final vanitySection = _buildVanitySection();

    if (state.serverId != widget.server.id ||
        (state.isPending(InviteOperation.load) && state.invites.isEmpty)) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: vanitySection),
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CupertinoActivityIndicator()),
          ),
        ],
      );
    }

    final failure = state.failureFor(InviteOperation.load);
    if (failure != null && state.invites.isEmpty) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: vanitySection),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      failure.message,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.greyple),
                    ),
                    const SizedBox(height: 12),
                    CupertinoButton(
                      onPressed: () => context.read<InvitesBloc>().add(
                        LoadServerInvites(widget.server.id!),
                      ),
                      child: const Text('Повторить'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (state.invites.isEmpty) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: vanitySection),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Text(
                'Приглашений пока нет',
                style: TextStyle(color: AppColors.greyple),
              ),
            ),
          ),
        ],
      );
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: vanitySection),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 24),
          sliver: SliverList.builder(
            itemCount: state.invites.length,
            itemBuilder: (context, index) {
              final invite = state.invites[index];
              return ServerInviteItem(
                key: ValueKey('invite_${invite.id ?? invite.code}'),
                invite: invite,
                isRevoking: _revokingId == invite.id,
                onCopy: () {
                  final url = invite.inviteUrl;
                  if (url != null) AppClipboard.copyText(context, url);
                },
                onRevoke: () => _revoke(invite),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => RoleScreenShell(
    title: 'Приглашения',
    subtitle: widget.server.name ?? 'Сервер',
    child: BlocBuilder<InvitesBloc, InvitesState>(
      builder: (context, state) => _buildContent(state),
    ),
  );
}
