import 'package:disalive/domain/models/ice_event.dart';
import 'package:disalive/presentation/features/ice_event/bloc/ice_event_bloc.dart';
import 'package:disalive/presentation/features/ice_event/widgets/ice_glass_surface.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:flutter/cupertino.dart';

/// Вкладка «Лидерборд» с закреплённой карточкой текущей позиции и пагинацией.
class IceEventLeaderboardTab extends StatefulWidget {
  const IceEventLeaderboardTab({
    super.key,
    required this.state,
    required this.onLoadMore,
    required this.onRefresh,
  });

  final IceEventState state;
  final VoidCallback onLoadMore;
  final VoidCallback onRefresh;

  @override
  State<IceEventLeaderboardTab> createState() => _IceEventLeaderboardTabState();
}

class _IceEventLeaderboardTabState extends State<IceEventLeaderboardTab> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 160) {
      if (widget.state.leaderboardHasMore &&
          !widget.state.isLoadingMoreLeaderboard) {
        widget.onLoadMore();
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.state.event?.me;
    final items = widget.state.leaderboardItems;

    return Column(
      children: [
        if (me != null) ...[
          _CurrentUserRankCard(me: me),
          const SizedBox(height: 12),
        ],
        Expanded(
          child: IceGlassCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: widget.state.isLoadingLeaderboard && items.isEmpty
                ? const Center(
                    child: CupertinoActivityIndicator(
                      color: IceEventPalette.iceHighlight,
                    ),
                  )
                : items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.chart_bar_alt_fill,
                          color: IceEventPalette.iceCyan.withValues(alpha: 0.6),
                          size: 36,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Пока никто не ударил по льду',
                          style: TextStyle(
                            color: IceEventPalette.iceHighlight.withValues(
                              alpha: 0.8,
                            ),
                            fontSize: 14,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    itemCount:
                        items.length +
                        (widget.state.isLoadingMoreLeaderboard ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= items.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Center(
                            child: CupertinoActivityIndicator(
                              color: IceEventPalette.iceHighlight,
                            ),
                          ),
                        );
                      }
                      final item = items[index];
                      return _LeaderboardRow(item: item);
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _CurrentUserRankCard extends StatelessWidget {
  const _CurrentUserRankCard({required this.me});

  final IceEventMe me;

  @override
  Widget build(BuildContext context) {
    final target = me.nextTarget;
    String motivator = 'Сделайте первый удар по льду!';
    if (target != null) {
      if (target.isLeader) {
        motivator =
            'Лидер #1 · отрыв +${IceEventFormatting.formatNumber(target.leadBy)}';
      } else if (target.targetRank != null && target.clicksNeeded > 0) {
        final namePart =
            (target.targetName != null && target.targetName!.isNotEmpty)
            ? ' (${target.targetName})'
            : '';
        motivator =
            'До #${target.targetRank}$namePart осталось ${IceEventFormatting.formatNumber(target.clicksNeeded)}';
      }
    } else if (me.clicks > 0 && me.rank != null) {
      motivator = 'Вы в таблице лидеров на #${me.rank}';
    }

    return IceGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      highlightBorder: true,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: IceEventPalette.iceCyan.withValues(alpha: 0.18),
              border: Border.all(
                color: IceEventPalette.iceCyan.withValues(alpha: 0.45),
              ),
            ),
            child: me.rank == 1
                ? const IceCrownIcon(size: 20)
                : Text(
                    me.rank != null ? '#${me.rank}' : '—',
                    style: const TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                      decoration: TextDecoration.none,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Ваша позиция',
                      style: TextStyle(
                        color: IceEventPalette.iceHighlight.withValues(
                          alpha: 0.9,
                        ),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: IceEventPalette.iceCyan.withValues(alpha: 0.25),
                      ),
                      child: const Text(
                        'Вы',
                        style: TextStyle(
                          color: IceEventPalette.iceHighlight,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  motivator,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: IceEventPalette.iceCyan.withValues(alpha: 0.92),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                IceEventFormatting.formatNumber(me.clicks),
                style: const TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                  decoration: TextDecoration.none,
                ),
              ),
              Text(
                'ударов',
                style: TextStyle(
                  color: IceEventPalette.iceHighlight.withValues(alpha: 0.65),
                  fontSize: 10,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({required this.item});

  final IceEventLeaderboardItem item;

  @override
  Widget build(BuildContext context) {
    final isFirst = item.rank == 1;
    final isTop3 = item.rank >= 1 && item.rank <= 3;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: item.isCurrentUser
            ? IceEventPalette.iceCyan.withValues(alpha: 0.20)
            : isFirst
            ? IceEventPalette.gold.withValues(alpha: 0.12)
            : IceEventPalette.iceHighlight.withValues(alpha: 0.05),
        border: Border.all(
          color: item.isCurrentUser
              ? IceEventPalette.iceCyan.withValues(alpha: 0.65)
              : isFirst
              ? IceEventPalette.gold.withValues(alpha: 0.4)
              : IceEventPalette.iceHighlight.withValues(alpha: 0.10),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Center(
              child: isFirst
                  ? const IceCrownIcon(size: 20)
                  : Text(
                      '#${item.rank}',
                      style: TextStyle(
                        color: isTop3
                            ? IceEventPalette.iceHighlight
                            : IceEventPalette.iceHighlight.withValues(
                                alpha: 0.7,
                              ),
                        fontSize: 13,
                        fontWeight: isTop3 ? FontWeight.w700 : FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        decoration: TextDecoration.none,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 8),
          BuildAvatar(
            url: item.avatarUrl,
            decorationUrl: item.avatarDecoration?.imageUrl,
            wh: 34,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    item.effectiveName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
                if (item.isCurrentUser) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: IceEventPalette.iceCyan.withValues(alpha: 0.28),
                    ),
                    child: const Text(
                      'Вы',
                      style: TextStyle(
                        color: IceEventPalette.iceHighlight,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            IceEventFormatting.formatNumber(item.clicks),
            style: const TextStyle(
              color: IceEventPalette.iceHighlight,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}
