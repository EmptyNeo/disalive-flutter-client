import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/guild_tag.dart';
import 'package:disalive/presentation/widgets/guild_tag_chip.dart';
import 'package:flutter/cupertino.dart';

class GuildTagPickerSheet extends StatefulWidget {
  const GuildTagPickerSheet({
    super.key,
    required this.availableTags,
    this.selectedServerId,
  });

  final List<GuildTag> availableTags;
  final int? selectedServerId;

  /// Возвращает выбранный `GuildTag`, `null` для «Без тега» (обёрнуто в record),
  /// или `null` если шторка закрыта без выбора.
  static Future<({GuildTag? tag})?> show(
    BuildContext context, {
    required List<GuildTag> availableTags,
    int? selectedServerId,
  }) {
    return showCupertinoModalPopup<({GuildTag? tag})>(
      context: context,
      builder: (_) => GuildTagPickerSheet(
        availableTags: availableTags,
        selectedServerId: selectedServerId,
      ),
    );
  }

  @override
  State<GuildTagPickerSheet> createState() => _GuildTagPickerSheetState();
}

class _GuildTagPickerSheetState extends State<GuildTagPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<GuildTag> get _filteredTags {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.availableTags;
    return widget.availableTags.where((item) {
      final tagMatch = item.tag.toLowerCase().contains(q);
      final serverMatch = (item.serverName ?? '').toLowerCase().contains(q);
      return tagMatch || serverMatch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.72;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final filtered = _filteredTags;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(maxHeight: maxHeight),
          decoration: BoxDecoration(
            color: AppColors.mainBackground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(
              color: AppColors.white.withValues(alpha: 0.12),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.greyple.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Тег сервера',
                        style: AppText.highTextStyle.copyWith(
                          color: AppColors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(28, 28),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Icon(
                        CupertinoIcons.xmark_circle_fill,
                        color: AppColors.greyple,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: CupertinoSearchTextField(
                  controller: _searchController,
                  placeholder: 'Поиск по тегу или серверу',
                  style: TextStyle(color: AppColors.white, fontSize: 14),
                  placeholderStyle: TextStyle(
                    color: AppColors.greyple,
                    fontSize: 14,
                  ),
                  backgroundColor: AppColors.actionGrey,
                  onChanged: (val) => setState(() => _query = val),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  children: [
                    if (_query.trim().isEmpty)
                      _buildRow(
                        leading: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.actionGrey,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            CupertinoIcons.xmark,
                            size: 16,
                            color: AppColors.greyple,
                          ),
                        ),
                        title: Text(
                          'Без тега',
                          style: AppText.mediumTextStyle.copyWith(
                            color: AppColors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        selected: widget.selectedServerId == null,
                        onTap: () => Navigator.of(context).pop((tag: null)),
                      ),
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            widget.availableTags.isEmpty
                                ? 'У ваших серверов пока нет тегов'
                                : 'Ничего не найдено',
                            style: AppText.lowTextStyle.copyWith(
                              color: AppColors.greyple,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      )
                    else
                      for (final item in filtered)
                        _buildRow(
                          leading: GuildTagChip(tag: item, interactive: false),
                          title: Text(
                            item.serverName ?? 'Сервер #${item.serverId}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.mediumTextStyle.copyWith(
                              color: AppColors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: widget.selectedServerId == item.serverId,
                          onTap: () => Navigator.of(context).pop((tag: item)),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow({
    required Widget leading,
    required Widget title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.blurple.withValues(alpha: 0.15)
              : AppColors.actionGrey.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.blurple : AppColors.divider,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(child: title),
            if (selected)
              Icon(
                CupertinoIcons.checkmark_alt,
                size: 18,
                color: AppColors.blurple,
              ),
          ],
        ),
      ),
    );
  }
}
