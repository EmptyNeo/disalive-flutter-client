import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/user_connection.dart';
import 'package:disalive/domain/repositories/connections_repository.dart';
import 'package:disalive/presentation/features/connections/bloc/connections_bloc.dart';
import 'package:disalive/presentation/features/connections/widgets/connection_platform_icon.dart';
import 'package:disalive/presentation/widgets/link_opener.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class UserConnectionsSection extends StatefulWidget {
  const UserConnectionsSection({
    super.key,
    required this.userId,
    this.repository,
  });

  final int userId;
  final ConnectionsRepository? repository;

  @override
  State<UserConnectionsSection> createState() => _UserConnectionsSectionState();
}

class _UserConnectionsSectionState extends State<UserConnectionsSection> {
  ConnectionsBloc? _bloc;

  @override
  void initState() {
    super.initState();
    final repo =
        widget.repository ??
        (sl.isRegistered<ConnectionsRepository>()
            ? sl<ConnectionsRepository>()
            : null);
    if (repo != null) {
      _bloc = ConnectionsBloc(repo, listenToOAuthCallbacks: false)
        ..add(LoadConnections(userId: widget.userId));
    }
  }

  @override
  void didUpdateWidget(covariant UserConnectionsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _bloc?.add(LoadConnections(userId: widget.userId));
    }
  }

  @override
  void dispose() {
    _bloc?.close();
    super.dispose();
  }

  Future<void> _onConnectionTap(UserConnection connection) async {
    if (connection.hasProfileUrl) {
      await LinkOpener.confirmAndOpen(context, connection.profileUrl!);
      return;
    }
    final copyValue = connection.handle?.trim().isNotEmpty == true
        ? connection.handle!.trim()
        : connection.effectiveName;
    await Clipboard.setData(ClipboardData(text: copyValue));
    if (!mounted) return;
    CustomToast.open(
      context: context,
      icon: CupertinoIcons.checkmark_alt,
      color: AppColors.green,
      message: 'Скопировано: $copyValue',
    );
  }

  @override
  Widget build(BuildContext context) {
    final bloc = _bloc;
    if (bloc == null) return const SizedBox.shrink();

    return BlocBuilder<ConnectionsBloc, ConnectionsState>(
      bloc: bloc,
      builder: (context, state) {
        final visibleConnections = state.connections
            .where((c) => c.showOnProfile)
            .toList();

        if (visibleConnections.isEmpty) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            key: const ValueKey('user_connections_section'),
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.actionGrey.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      CupertinoIcons.link,
                      size: 14,
                      color: AppColors.greyple,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'ИНТЕГРАЦИИ',
                      style: AppText.lowTextStyle.copyWith(
                        color: AppColors.greyple,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final crossAxisCount = visibleConnections.length == 1
                        ? 1
                        : (constraints.maxWidth >= 260 ? 2 : 1);
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      itemCount: visibleConnections.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        mainAxisExtent: 52,
                      ),
                      itemBuilder: (context, index) =>
                          _buildConnectionChip(visibleConnections[index]),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildConnectionChip(UserConnection connection) {
    return GestureDetector(
      key: ValueKey('profile_connection_chip_${connection.id}'),
      onTap: () => _onConnectionTap(connection),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.mainBackground.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.divider,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            ConnectionPlatformIcon(
              platform: connection.platformType,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    connection.effectiveName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.lowTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    connection.effectivePlatformLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.lowTextStyle.copyWith(
                      color: AppColors.greyple,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              connection.hasProfileUrl
                  ? CupertinoIcons.arrow_up_right
                  : CupertinoIcons.doc_on_doc,
              size: 13,
              color: AppColors.greyple,
            ),
          ],
        ),
      ),
    );
  }
}
