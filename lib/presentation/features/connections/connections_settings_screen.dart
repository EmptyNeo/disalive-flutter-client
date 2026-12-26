import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/connection_platform.dart';
import 'package:disalive/domain/models/connection_platform_info.dart';
import 'package:disalive/domain/models/user_connection.dart';
import 'package:disalive/presentation/bloc/theme/theme_cubit.dart';
import 'package:disalive/presentation/bloc/theme/theme_state.dart';
import 'package:disalive/presentation/features/connections/bloc/connections_bloc.dart';
import 'package:disalive/presentation/features/connections/widgets/connection_platform_icon.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:disalive/presentation/widgets/link_opener.dart';
import 'package:disalive/presentation/widgets/modals/confirmation_modal.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

class ConnectionsSettingsScreen extends StatefulWidget {
  const ConnectionsSettingsScreen({
    super.key,
    this.bloc,
    this.onLaunchUrl,
  });

  final ConnectionsBloc? bloc;
  final Future<bool> Function(Uri uri)? onLaunchUrl;

  static Future<void> open(BuildContext context) {
    return SwipeToDismissRoute.push(
      context,
      (_) => const ConnectionsSettingsScreen(),
    );
  }

  @override
  State<ConnectionsSettingsScreen> createState() =>
      _ConnectionsSettingsScreenState();
}

class _ConnectionsSettingsScreenState extends State<ConnectionsSettingsScreen> {
  late final ConnectionsBloc _bloc;
  late final bool _ownsBloc;
  int _lastAuthorizeNonce = 0;
  int _lastToastNonce = 0;

  @override
  void initState() {
    super.initState();
    if (widget.bloc != null) {
      _bloc = widget.bloc!;
      _ownsBloc = false;
    } else {
      _bloc = sl<ConnectionsBloc>();
      _ownsBloc = true;
    }
    _bloc.add(const LoadConnections(forceRefresh: true));
  }

  @override
  void dispose() {
    if (_ownsBloc) {
      _bloc.close();
    }
    super.dispose();
  }

  Future<void> _openAuthorizeUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) {
      if (mounted) {
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.exclamationmark_circle_fill,
          color: AppColors.errorRed,
          message: 'Некорректная ссылка авторизации',
        );
      }
      return;
    }

    final launched = widget.onLaunchUrl != null
        ? await widget.onLaunchUrl!(uri)
        : await launchUrl(uri, mode: LaunchMode.externalApplication);

    if (!launched && mounted) {
      CustomToast.open(
        context: context,
        icon: CupertinoIcons.exclamationmark_circle_fill,
        color: AppColors.errorRed,
        message: 'Не удалось открыть браузер для авторизации',
      );
    }
  }

  Future<void> _confirmDelete(UserConnection connection) async {
    final confirmed =
        await showConfirmationDialog(
          context,
          title: 'Отвязать аккаунт',
          description:
              'Отвязать ${connection.effectivePlatformLabel} (${connection.effectiveName}) от вашего профиля?',
          confirmText: 'Отвязать',
        ) ??
        false;

    if (confirmed && mounted) {
      _bloc.add(DeleteConnection(connection.id));
    }
  }

  List<ConnectionPlatformInfo> _resolvePlatforms(ConnectionsState state) {
    if (state.platforms.isNotEmpty) {
      return state.platforms;
    }
    return ConnectionPlatform.supported
        .map(
          (p) => ConnectionPlatformInfo(
            platform: p.value,
            label: p.label,
            authType: 'oauth2',
            configured: true,
          ),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final content = BlocConsumer<ConnectionsBloc, ConnectionsState>(
      bloc: _bloc,
      listener: (context, state) {
        if (state.authorizeNonce > _lastAuthorizeNonce &&
            state.authorizeUrl != null &&
            state.authorizeUrl!.isNotEmpty) {
          _lastAuthorizeNonce = state.authorizeNonce;
          _openAuthorizeUrl(state.authorizeUrl!);
        }
        if (state.toastNonce > _lastToastNonce &&
            state.toastMessage != null &&
            state.toastMessage!.isNotEmpty) {
          _lastToastNonce = state.toastNonce;
          CustomToast.open(
            context: context,
            icon: state.toastIsError
                ? CupertinoIcons.exclamationmark_circle_fill
                : CupertinoIcons.checkmark_alt_circle_fill,
            color: state.toastIsError ? AppColors.errorRed : AppColors.green,
            message: state.toastMessage!,
          );
        }
      },
      builder: (context, state) {
        final platforms = _resolvePlatforms(state);

        return CupertinoPageScaffold(
          backgroundColor: CupertinoColors.transparent,
          child: SafeArea(
            bottom: false,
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
                      Column(
                        children: [
                          Container(
                            height: 58,
                            padding: const EdgeInsets.fromLTRB(58, 0, 16, 0),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: AppColors.white.withValues(alpha: 0.08),
                                  width: 1,
                                ),
                              ),
                            ),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Интеграции',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.highTextStyle.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 18,
                              ),
                            ),
                          ),
                          Expanded(
                            child: CustomScrollView(
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              slivers: [
                                CupertinoSliverRefreshControl(
                                  onRefresh: () async {
                                    _bloc.add(
                                      const LoadConnections(
                                        forceRefresh: true,
                                        silent: true,
                                      ),
                                    );
                                    await Future<void>.delayed(
                                      const Duration(milliseconds: 250),
                                    );
                                  },
                                ),
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    16,
                                    32,
                                  ),
                                  sliver: SliverList(
                                    delegate: SliverChildListDelegate([
                                      _buildAddSectionHeader(),
                                      const SizedBox(height: 12),
                                      _buildPlatformsGrid(platforms, state),
                                      const SizedBox(height: 24),
                                      _buildConnectedHeader(
                                        state.connections.length,
                                      ),
                                      const SizedBox(height: 8),
                                      _buildConnectedList(state),
                                    ]),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const CustomBackButton(positioned: 11),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    try {
      context.read<ThemeCubit>();
      return BlocBuilder<ThemeCubit, ThemeState>(
        builder: (_, _) => content,
      );
    } catch (_) {
      return content;
    }
  }

  Widget _buildAddSectionHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ДОБАВИТЬ АККАУНТЫ В ПРОФИЛЬ',
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Подключайте внешние сервисы через официальную авторизацию. Привязанные аккаунты можно скрыть или показать в профиле.',
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 12.5,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildPlatformsGrid(
    List<ConnectionPlatformInfo> platforms,
    ConnectionsState state,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 520
            ? 4
            : (constraints.maxWidth >= 340 ? 3 : 2);
        const spacing = 8.0;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: platforms.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            mainAxisExtent: 82,
          ),
          itemBuilder: (context, index) {
            final info = platforms[index];
            final isAuthorizing = state.authorizingPlatform == info.platform;
            final isConfigured = info.configured;

            return Opacity(
              opacity: isConfigured ? 1.0 : 0.45,
              child: GestureDetector(
                key: ValueKey('connection_platform_tile_${info.platform}'),
                onTap: state.authorizingPlatform != null
                    ? null
                    : () => _bloc.add(StartConnectionOAuth(info.platform)),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.actionGrey,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.divider,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        height: 28,
                        child: Center(
                          child: isAuthorizing
                              ? const CupertinoActivityIndicator(radius: 10)
                              : ConnectionPlatformIcon(
                                  platform: info.platformType,
                                  size: 26,
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        info.effectiveLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppText.lowTextStyle.copyWith(
                          color: AppColors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildConnectedHeader(int count) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'ПОДКЛЮЧЁННЫЕ АККАУНТЫ',
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.greyple,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.divider),
          ),
          child: Text(
            '$count',
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildConnectedList(ConnectionsState state) {
    if (state.isLoading && !state.hasLoaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }

    if (state.errorMessage != null && state.connections.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            Text(
              state.errorMessage!,
              textAlign: TextAlign.center,
              style: AppText.lowTextStyle.copyWith(
                color: AppColors.greyple,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 10),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: AppColors.blurple,
              borderRadius: BorderRadius.circular(10),
              onPressed: () =>
                  _bloc.add(const LoadConnections(forceRefresh: true)),
              child: Text(
                'Повторить',
                style: AppText.lowTextStyle.copyWith(
                  color: CupertinoColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (state.connections.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'Пока нет подключённых аккаунтов.\nВыберите платформу выше, чтобы привязать профиль.',
            textAlign: TextAlign.center,
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.greyple,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (int i = 0; i < state.connections.length; i++) ...[
          if (i > 0)
            Container(
              height: 1,
              color: AppColors.divider,
            ),
          _buildConnectedRow(state.connections[i], state),
        ],
      ],
    );
  }

  Widget _buildConnectedRow(
    UserConnection connection,
    ConnectionsState state,
  ) {
    final isBusy = state.updatingIds.contains(connection.id);

    return Padding(
      key: ValueKey('connected_account_row_${connection.id}'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ConnectionPlatformIcon(
                platform: connection.platformType,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            connection.effectiveName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.mediumTextStyle.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (connection.isVerified) ...[
                          const SizedBox(width: 5),
                          Icon(
                            CupertinoIcons.checkmark_seal_fill,
                            size: 15,
                            color: AppColors.blurple,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      connection.effectivePlatformLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.lowTextStyle.copyWith(
                        color: AppColors.greyple,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (connection.hasProfileUrl)
                CupertinoButton(
                  padding: const EdgeInsets.all(6),
                  minimumSize: const Size(32, 32),
                  onPressed: () => LinkOpener.confirmAndOpen(
                    context,
                    connection.profileUrl!,
                  ),
                  child: Icon(
                    CupertinoIcons.arrow_up_right_square,
                    size: 19,
                    color: AppColors.greyple,
                  ),
                ),
              CupertinoButton(
                key: ValueKey('delete_connection_btn_${connection.id}'),
                padding: const EdgeInsets.all(6),
                minimumSize: const Size(32, 32),
                onPressed: isBusy ? null : () => _confirmDelete(connection),
                child: isBusy
                    ? const CupertinoActivityIndicator(radius: 9)
                    : Icon(
                        CupertinoIcons.trash,
                        size: 19,
                        color: AppColors.errorRed,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(width: 40),
              Expanded(
                child: Text(
                  'Показывать в профиле',
                  style: AppText.lowTextStyle.copyWith(
                    color: AppColors.greyple,
                    fontSize: 13,
                  ),
                ),
              ),
              CupertinoSwitch(
                key: ValueKey('toggle_connection_switch_${connection.id}'),
                value: connection.showOnProfile,
                activeTrackColor: AppColors.blurple,
                onChanged: isBusy
                    ? null
                    : (val) => _bloc.add(
                        ToggleConnectionVisibility(
                          id: connection.id,
                          showOnProfile: val,
                        ),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
