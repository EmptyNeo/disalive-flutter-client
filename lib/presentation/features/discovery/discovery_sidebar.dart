import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/presentation/features/bots/bot_discovery_sidebar.dart';
import 'package:disalive/presentation/features/server/server_discovery_sidebar.dart';
import 'package:flutter/cupertino.dart';

enum DiscoverySection { servers, apps }

class DiscoverySidebar extends StatefulWidget {
  const DiscoverySidebar({
    super.key,
    required this.onOpenServer,
    required this.onJoinedServer,
    required this.gridView,
    this.isReconnect = false,
    this.initialSection = DiscoverySection.servers,
  });

  final ValueChanged<Server> onOpenServer;
  final ValueChanged<Server> onJoinedServer;
  final bool gridView;
  final bool isReconnect;
  final DiscoverySection initialSection;

  @override
  State<DiscoverySidebar> createState() => _DiscoverySidebarState();
}

class _DiscoverySidebarState extends State<DiscoverySidebar> {
  late DiscoverySection _section = widget.initialSection;

  Widget _buildSectionSwitcher() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.mainBackground.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          _tab(
            key: const ValueKey('discovery_tab_servers'),
            section: DiscoverySection.servers,
            icon: CupertinoIcons.compass_fill,
            label: 'Серверы',
          ),
          const SizedBox(width: 4),
          _tab(
            key: const ValueKey('discovery_tab_apps'),
            section: DiscoverySection.apps,
            icon: CupertinoIcons.square_grid_2x2_fill,
            label: 'Приложения',
          ),
        ],
      ),
    );
  }

  Widget _tab({
    required Key key,
    required DiscoverySection section,
    required IconData icon,
    required String label,
  }) {
    final selected = _section == section;
    return Expanded(
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (_section == section) return;
          setState(() => _section = section);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.white : CupertinoColors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? AppColors.dark : AppColors.white,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.lowTextStyle.copyWith(
                    color: selected ? AppColors.dark : AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final switcher = _buildSectionSwitcher();
    if (_section == DiscoverySection.apps) {
      return BotDiscoverySidebar(
        gridView: widget.gridView,
        isReconnect: widget.isReconnect,
        topTabs: switcher,
      );
    }
    return ServerDiscoverySidebar(
      gridView: widget.gridView,
      onOpenServer: widget.onOpenServer,
      onJoinedServer: widget.onJoinedServer,
      topTabs: switcher,
    );
  }
}
