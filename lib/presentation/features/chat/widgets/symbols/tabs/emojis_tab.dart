import 'dart:math' as math;

import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/emojis/emoji_definition.dart';
import 'package:disalive/domain/models/preferred_emoji.dart';
import 'package:disalive/domain/models/preferred_reaction.dart';
import 'package:disalive/domain/services/emojis_handler.dart';
import 'package:disalive/presentation/widgets/custom_divider.dart';
import 'package:disalive/presentation/widgets/emoji_widget.dart';
import 'package:flutter/cupertino.dart';

class EmojisTab extends StatefulWidget {
  final Function(EmojiDefinition emoji) onTap;
  final VoidCallback? onBackspace;
  final List<PreferredReaction>? preferredReactions;
  final List<PreferredEmoji>? preferredEmojis;

  /// Обработчик нажатия на часто используемый эмодзи по сохранённому токену.
  /// Если не задан, используется разбор токена через
  /// [EmojisHandler] и вызов [onTap].
  final Function(String emojiToken)? onFrequentEmojiTap;

  const EmojisTab({
    super.key,
    required this.onTap,
    this.onBackspace,
    this.preferredReactions,
    this.preferredEmojis,
    this.onFrequentEmojiTap,
  });

  @override
  State<EmojisTab> createState() => _EmojisTabState();
}

class _EmojisTabState extends State<EmojisTab> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  List<String> _categories = [];
  final frequentKey = 'frequent';
  final frequentEmojisKey = 'frequent-emojis';
  double _contentWidth = 0;

  bool get _hasFrequentReactions => _frequentReactions.isNotEmpty;

  bool get _hasFrequentEmojis => _frequentEmojis.isNotEmpty;

  List<EmojiDefinition> get _frequentReactions => [
    for (final reaction in widget.preferredReactions ?? <PreferredReaction>[])
      if (EmojisHandler.instance.getEmojiByName(reaction.nameReaction ?? '')
          case final emoji?)
        if (EmojisHandler.instance.getSheetDataByCategory(
              emoji.categoryName ?? '',
            ) !=
            null)
          emoji,
  ];

  List<(String, EmojiDefinition)> get _frequentEmojis => [
    for (final preferred in widget.preferredEmojis ?? <PreferredEmoji>[])
      if (preferred.emoji case final token?)
        if (EmojisHandler.instance.getEmojiByName(token) case final emoji?)
          if (EmojisHandler.instance.getSheetDataByCategory(
                emoji.categoryName ?? '',
              ) !=
              null)
            (token, emoji),
  ];

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void didUpdateWidget(covariant EmojisTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferredReactions != widget.preferredReactions ||
        oldWidget.preferredEmojis != widget.preferredEmojis) {
      _loadCategories();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildSearchResults() {
    final results = EmojisHandler.instance.search(_searchQuery);
    if (results.isEmpty) {
      return Center(
        child: Text(
          'Эмодзи не найдены',
          style: AppText.mediumTextStyle.copyWith(color: AppColors.greyple),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final cellSize = (constraints.maxWidth - 16 - 7 * 4) / 8;
        final emojiSize = math.max(1.0, math.min(30.0, cellSize - 2));
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(8, 50, 8, 8),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 8,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
          ),
          itemCount: results.length,
          itemBuilder: (context, index) {
            final emoji = results[index];
            final sheet = EmojisHandler.instance.getSheetDataByCategory(
              emoji.categoryName ?? '',
            );
            if (sheet == null) return const SizedBox.shrink();
            return Center(
              child: EmojiWidget(
                emoji: emoji,
                sheetData: sheet,
                size: emojiSize,
                frameInset: 1,
                onTap: widget.onTap,
                animate: sheet.isNetworkAsset && emoji.isAnimated,
              ),
            );
          },
        );
      },
    );
  }

  void _loadCategories() {
    _categories = EmojisHandler.instance.categoryNames;

    if (_hasFrequentEmojis) {
      _categories.insert(0, frequentEmojisKey);
    }
    if (_hasFrequentReactions) {
      _categories.insert(0, frequentKey);
    }
  }

  int _sectionCount(String name) {
    if (name == frequentKey) {
      return _frequentReactions.length;
    }
    if (name == frequentEmojisKey) {
      return _frequentEmojis.length;
    }
    return EmojisHandler.instance.getSheetDataByName(name)?.emojis.length ?? 0;
  }

  String _sectionTitle(String name) {
    if (name == frequentKey) return 'Частые реакции';
    if (name == frequentEmojisKey) return 'Частые эмодзи';
    return name;
  }

  double _categoryExtent(String name, double width) {
    final isFrequent = name == frequentKey || name == frequentEmojisKey;
    final count = _sectionCount(name);
    final style = AppText.lowTextStyle.copyWith(
      color: AppColors.greyple,
      fontWeight: FontWeight.w600,
      letterSpacing: 1,
    );
    final painter = TextPainter(
      text: TextSpan(text: _sectionTitle(name), style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width - 4);
    final headerHeight = painter.height + (isFrequent ? 4 : 8);
    painter.dispose();

    final rows = (count + 7) ~/ 8;
    final cellSize = (width - 7 * 4) / 8;
    final gridHeight = rows == 0 ? 0.0 : rows * cellSize + (rows - 1) * 4;
    return headerHeight + gridHeight + (isFrequent ? 8 : 16);
  }

  void _scrollToCategory(String categoryName) {
    final index = _categories.indexOf(categoryName);
    if (index < 0 || !_scrollController.hasClients) return;

    // The list has exact extents, so even sections outside the viewport have
    // a stable offset and do not need a mounted BuildContext.
    // Keep the selected section below the floating search field.
    var offset = 0.0;
    for (var i = 0; i < index; i++) {
      offset += _categoryExtent(_categories[i], _contentWidth);
    }
    _scrollController.animateTo(
      offset.clamp(0.0, _scrollController.position.maxScrollExtent),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              child: _searchQuery.trim().isNotEmpty
                  ? _buildSearchResults()
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        _contentWidth = constraints.maxWidth - 16;
                        return ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(8, 50, 8, 8),
                          itemCount: _categories.length,
                          itemExtentBuilder: (index, _) => _categoryExtent(
                            _categories[index],
                            _contentWidth,
                          ),
                          itemBuilder: (context, index) {
                            final categoryName = _categories[index];

                            if (categoryName == frequentKey) {
                              return _buildFrequentCategory(context);
                            }
                            if (categoryName == frequentEmojisKey) {
                              return _buildFrequentEmojisCategory(context);
                            }

                            final sheetData = EmojisHandler.instance
                                .getSheetDataByName(categoryName);
                            if (sheetData == null) {
                              return const SizedBox.shrink();
                            }

                            return Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: 8,
                                      left: 4,
                                    ),
                                    child: Text(
                                      categoryName,
                                      style: AppText.lowTextStyle.copyWith(
                                        color: AppColors.greyple,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ),
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      final cellSize =
                                          (constraints.maxWidth - 7 * 4) / 8;
                                      final emojiSize = math.max(
                                        1.0,
                                        math.min(30.0, cellSize - 2),
                                      );
                                      return GridView.builder(
                                        shrinkWrap: true,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        padding: EdgeInsets.zero,
                                        gridDelegate:
                                            const SliverGridDelegateWithFixedCrossAxisCount(
                                              crossAxisCount: 8,
                                              mainAxisSpacing: 4,
                                              crossAxisSpacing: 4,
                                            ),
                                        itemCount: sheetData.emojis.length,
                                        itemBuilder: (context, i) {
                                          final emoji = sheetData.emojis.values
                                              .elementAt(i);
                                          return Center(
                                            child: EmojiWidget(
                                              emoji: emoji,
                                              sheetData: sheetData,
                                              size: emojiSize,
                                              frameInset: 1,
                                              onTap: widget.onTap,
                                              animate:
                                                  sheetData.isNetworkAsset &&
                                                  emoji.isAnimated,
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
            const CustomDivider(),
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: _categories.length,
                itemBuilder: (context, index) {
                  final categoryName = _categories[index];

                  // 🎯 СПЕЦИАЛЬНАЯ ОБРАБОТКА ДЛЯ КАТЕГОРИЙ "ЧАСТЫЕ"
                  if (categoryName == frequentKey ||
                      categoryName == frequentEmojisKey) {
                    return GestureDetector(
                      key: ValueKey('emoji-category-$categoryName'),
                      onTap: () => _scrollToCategory(categoryName),
                      child: Container(
                        width: 36,
                        margin: EdgeInsets.only(
                          left: index == 0 ? 0 : 2,
                          right: 2,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: AppColors.white.withValues(alpha: 0.05),
                        ),
                        child: Center(
                          child: Icon(
                            CupertinoIcons.clock,
                            color: AppColors.greyple,
                            size: 24,
                          ),
                        ),
                      ),
                    );
                  }

                  final sheetData = EmojisHandler.instance.getSheetDataByName(
                    categoryName,
                  );

                  if (sheetData == null) return const SizedBox.shrink();

                  final firstEmoji = sheetData.emojis.values.firstOrNull;

                  return GestureDetector(
                    key: ValueKey('emoji-category-$categoryName'),
                    onTap: () => _scrollToCategory(categoryName),
                    child: Container(
                      width: 36,
                      margin: EdgeInsets.only(
                        left: index == 0 ? 0 : 2,
                        right: 2,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: AppColors.white.withValues(alpha: 0.05),
                      ),
                      child: Center(
                        child: firstEmoji != null
                            ? EmojiWidget(
                                emoji: firstEmoji,
                                sheetData: sheetData,
                                size: 24,
                                frameInset: 1,
                                animate: false,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        Positioned(
          top: 8,
          left: 8,
          right: 8,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: CupertinoTextField(
              controller: _searchController,
              placeholder: 'Поиск эмодзи...',
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              prefix: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(
                  CupertinoIcons.search,
                  color: AppColors.greyple,
                  size: 16,
                ),
              ),
              style: AppText.mediumTextStyle.copyWith(color: AppColors.white),
              placeholderStyle: AppText.mediumTextStyle.copyWith(
                color: AppColors.greyple,
              ),
              decoration: BoxDecoration(
                color: AppColors.lightGrey.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.white.withValues(alpha: 0.15),
                ),
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
          ),
        ),
        if (widget.onBackspace != null) ...[
          Positioned(
            bottom: 46,
            right: 4,
            child: GestureDetector(
              onTap: widget.onBackspace,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: AppColors.lightGrey,
                  border: Border.all(color: AppColors.divider, width: 0.5),
                ),
                child: Icon(
                  CupertinoIcons.delete_left,
                  color: AppColors.greyple,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFrequentCategory(BuildContext context) {
    final reactions = _frequentReactions;
    if (reactions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4, left: 4),
            child: Text(
              'Частые реакции',
              style: AppText.lowTextStyle.copyWith(
                color: AppColors.greyple,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final cellSize = (constraints.maxWidth - 7 * 4) / 8;
              final emojiSize = math.max(1.0, math.min(30.0, cellSize - 2));
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 8,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                ),
                itemCount: reactions.length,
                itemBuilder: (context, i) {
                  return _buildFrequentCell(reactions[i], emojiSize);
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFrequentEmojisCategory(BuildContext context) {
    final frequentEmojis = _frequentEmojis;
    if (frequentEmojis.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4, left: 4),
            child: Text(
              'Частые эмодзи',
              style: AppText.lowTextStyle.copyWith(
                color: AppColors.greyple,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final cellSize = (constraints.maxWidth - 7 * 4) / 8;
              final emojiSize = math.max(1.0, math.min(30.0, cellSize - 2));
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 8,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                ),
                itemCount: frequentEmojis.length,
                itemBuilder: (context, i) {
                  final (token, emoji) = frequentEmojis[i];

                  final sheetData = EmojisHandler.instance
                      .getSheetDataByCategory(emoji.categoryName ?? '');

                  if (sheetData == null) return const SizedBox.shrink();

                  return Center(
                    child: EmojiWidget(
                      emoji: emoji,
                      sheetData: sheetData,
                      size: emojiSize,
                      frameInset: 1,
                      animate: sheetData.isNetworkAsset && emoji.isAnimated,
                      onTap: (_) {
                        final handler = widget.onFrequentEmojiTap;
                        if (handler != null) {
                          handler(token);
                        } else {
                          widget.onTap(emoji);
                        }
                      },
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFrequentCell(EmojiDefinition? emoji, double emojiSize) {
    if (emoji == null) return const SizedBox.shrink();

    final sheetData = EmojisHandler.instance.getSheetDataByCategory(
      emoji.categoryName ?? '',
    );

    if (sheetData == null) return const SizedBox.shrink();

    return Center(
      child: EmojiWidget(
        emoji: emoji,
        sheetData: sheetData,
        size: emojiSize,
        frameInset: 1,
        onTap: widget.onTap,
        animate: sheetData.isNetworkAsset && emoji.isAnimated,
      ),
    );
  }
}
