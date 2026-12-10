import 'package:cached_network_image/cached_network_image.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/bot_install_targets.dart';
import 'package:disalive/presentation/features/bots/bloc/bot_install_bloc.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/utils/ui/pluralize.dart';
import 'package:disalive/presentation/widgets/actions/action_button.dart';
import 'package:disalive/presentation/widgets/actions/action_header.dart';
import 'package:disalive/presentation/widgets/error_state_view.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class AddBotToServerScreen extends StatefulWidget {
  final String botUsername;
  final String botName;

  const AddBotToServerScreen({
    super.key,
    required this.botUsername,
    required this.botName,
  });

  static Future<int?> open(
    BuildContext context, {
    required String botUsername,
    required String botName,
  }) {
    return SwipeToDismissRoute.push<int>(
      context,
      (_) => BlocProvider(
        create: (_) =>
            sl<BotInstallBloc>()..add(LoadBotInstallTargets(botUsername)),
        child: AddBotToServerScreen(
          botUsername: botUsername,
          botName: botName,
        ),
      ),
    );
  }

  @override
  State<AddBotToServerScreen> createState() => _AddBotToServerScreenState();
}

class _AddBotToServerScreenState extends State<AddBotToServerScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    context.read<BotInstallBloc>().add(
      SearchBotInstallServers(_searchController.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BotInstallBloc, BotInstallState>(
      listenWhen: (previous, current) =>
          previous.submitError != current.submitError ||
          previous.installedCount != current.installedCount,
      listener: (context, state) {
        if (state.submitError != null && state.installedCount == null) {
          CustomToast.open(
            context: context,
            icon: CupertinoIcons.exclamationmark_circle,
            color: AppColors.errorRed,
            message: state.submitError!,
          );
          context.read<BotInstallBloc>().add(const ClearBotInstallError());
        } else if (state.installedCount != null && state.installedCount! > 0) {
          final count = state.installedCount!;
          CustomToast.open(
            context: context,
            icon: CupertinoIcons.checkmark_alt,
            color: AppColors.green,
            message: count == 1
                ? 'Приложение добавлено на сервер'
                : 'Приложение добавлено на ${Pluralize.servers(count)}',
          );
          Navigator.of(context).pop(count);
        }
      },
      builder: (context, state) {
        final selectedCount = state.selectedServerIds.length;
        final canSubmit = selectedCount > 0 && !state.isSubmitting;
        final buttonTitle = selectedCount <= 1
            ? 'Добавить на сервер'
            : 'Добавить на ${Pluralize.servers(selectedCount)}';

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
                      Positioned.fill(
                        child: CustomScrollView(
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          slivers: [
                            SliverToBoxAdapter(
                              child: ActionHeader(
                                title: 'Добавить приложение',
                                subtitle:
                                    'Выберите сервер для ${widget.botName}',
                              ),
                            ),
                            SliverToBoxAdapter(child: _buildSearchField()),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 14),
                            ),
                            _buildContentSliver(state),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 88),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: ActionButton(
                          onTap: () => context.read<BotInstallBloc>().add(
                            const SubmitBotInstall(),
                          ),
                          canPress: canSubmit,
                          isLoading: state.isSubmitting,
                          title: buttonTitle,
                        ),
                      ),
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

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.lightGrey,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            Icon(CupertinoIcons.search, color: AppColors.greyple, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: CupertinoTextField(
                key: const ValueKey('bot_install_server_search'),
                controller: _searchController,
                placeholder: 'Поиск сервера',
                placeholderStyle: TextStyle(
                  color: AppColors.greyple,
                  fontSize: 14,
                ),
                style: TextStyle(color: AppColors.white, fontSize: 14),
                decoration: null,
                padding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContentSliver(BotInstallState state) {
    if (state.isLoading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CupertinoActivityIndicator()),
      );
    }

    if (state.error != null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: ErrorStateView(
          failure: state.error!,
          onRetry: () => context.read<BotInstallBloc>().add(
            LoadBotInstallTargets(widget.botUsername),
          ),
        ),
      );
    }

    final servers = state.filteredServers;
    if (servers.isEmpty) {
      final hasQuery = state.searchQuery.trim().isNotEmpty;
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              hasQuery
                  ? 'Серверы не найдены'
                  : 'У вас нет серверов, на которые можно добавить приложение',
              textAlign: TextAlign.center,
              style: AppText.mediumTextStyle.copyWith(color: AppColors.greyple),
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      sliver: SliverList.separated(
        itemCount: servers.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (context, index) {
          final server = servers[index];
          final selected = state.selectedServerIds.contains(server.id);
          return _ServerTargetRow(
            server: server,
            selected: selected,
            onTap: server.installed
                ? null
                : () => context.read<BotInstallBloc>().add(
                    ToggleBotInstallServer(server.id),
                  ),
          );
        },
      ),
    );
  }
}

class _ServerTargetRow extends StatelessWidget {
  final BotInstallTargetServer server;
  final bool selected;
  final VoidCallback? onTap;

  const _ServerTargetRow({
    required this.server,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: ValueKey('bot_install_server_${server.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.blurple.withValues(alpha: 0.16)
              : AppColors.lightGrey.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? AppColors.blurple.withValues(alpha: 0.65)
                : AppColors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          children: [
            _buildAvatar(),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                server.name.isNotEmpty ? server.name : 'Сервер',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.mediumTextStyle.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 10),
            if (server.installed)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Добавлен',
                  style: AppText.lowTextStyle.copyWith(
                    color: AppColors.green,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else
              Icon(
                selected
                    ? CupertinoIcons.check_mark_circled_solid
                    : CupertinoIcons.circle,
                color: selected ? AppColors.blurple : AppColors.greyple,
                size: 22,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    final trimmed = server.name.trim();
    final initial = trimmed.isEmpty
        ? '?'
        : trimmed.characters.first.toUpperCase();
    final url = server.avatarUrl;
    final fallback = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      color: AppColors.blurple,
      child: Text(
        initial,
        style: TextStyle(
          color: AppColors.onBlurple,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: url == null
          ? fallback
          : CachedNetworkImage(
              imageUrl: url,
              width: 40,
              height: 40,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => fallback,
            ),
    );
  }
}
