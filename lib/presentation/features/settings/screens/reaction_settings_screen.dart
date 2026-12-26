import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/presentation/bloc/theme/theme_cubit.dart';
import 'package:disalive/presentation/bloc/theme/theme_state.dart';
import 'package:disalive/presentation/features/reactions/reaction_bottom_sheet.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/widgets/buttons/glass_icon_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ReactionSettingsScreen extends StatelessWidget {
  const ReactionSettingsScreen({super.key});

  static const List<String> quickPresets = [
    ':heart:',
    ':fire:',
    ':joy:',
    ':heart_eyes:',
    ':clap:',
    ':ok_hand:',
    ':sob:',
    ':100:',
  ];

  static Future<void> open(BuildContext context) {
    return SwipeToDismissRoute.push(
      context,
      (_) => const ReactionSettingsScreen(),
    );
  }

  void _openEmojiPicker(BuildContext context) {
    final themeCubit = context.read<ThemeCubit>();
    ReactionBottomSheet.show(
      context,
      preferredReactions: null,
      onReactionSelected: (emoji) {
        themeCubit.setDoubleTapReaction(emoji.token);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ThemeCubit, ThemeState>(
      builder: (context, state) {
        final enabled = state.doubleTapReactionEnabled;
        final selectedReaction = state.doubleTapReaction;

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
                  color: state.isViceCity ? null : AppColors.mainBackground,
                  gradient: AppColors.backgroundGradient,
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.12),
                    width: 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          left: 16,
                          right: 16,
                          top: 16,
                          bottom: 4,
                        ),
                        child: Row(
                          children: [
                            GlassIconButton(
                              icon: CupertinoIcons.back,
                              onTap: () => Navigator.of(context).pop(),
                              size: 36,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Быстрая реакция',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.highTextStyle,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        height: 1,
                        color: AppColors.white.withValues(alpha: 0.10),
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                          children: [
                            _buildToggleCard(context, enabled),
                            const SizedBox(height: 16),
                            AnimatedOpacity(
                              duration: const Duration(milliseconds: 180),
                              opacity: enabled ? 1.0 : 0.45,
                              child: IgnorePointer(
                                ignoring: !enabled,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildSelectedReactionCard(
                                      context,
                                      selectedReaction,
                                    ),
                                    const SizedBox(height: 18),
                                    Text(
                                      'ПОПУЛЯРНЫЕ РЕАКЦИИ',
                                      style: AppText.lowTextStyle.copyWith(
                                        color: AppColors.greyple,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    _buildPresetsGrid(
                                      context,
                                      selectedReaction,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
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

  Widget _buildToggleCard(BuildContext context, bool enabled) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.lightGrey.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: enabled
              ? AppColors.accent.withValues(alpha: 0.4)
              : AppColors.divider,
          width: enabled ? 1 : 0.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(
              CupertinoIcons.heart_fill,
              color: AppColors.accent,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Реакция по двойному нажатию',
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Дважды нажмите на сообщение, чтобы поставить реакцию',
                  style: AppText.lowTextStyle.copyWith(
                    color: AppColors.greyple,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          CupertinoSwitch(
            key: const ValueKey('double_tap_reaction_switch'),
            value: enabled,
            activeTrackColor: AppColors.accent,
            onChanged: (value) =>
                context.read<ThemeCubit>().setDoubleTapReactionEnabled(value),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedReactionCard(
    BuildContext context,
    String selectedReaction,
  ) {
    return GestureDetector(
      key: const ValueKey('double_tap_reaction_picker_button'),
      onTap: () => _openEmojiPicker(context),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.lightGrey.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider, width: 0.5),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.actionGrey,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.accent.withValues(alpha: 0.45),
                ),
              ),
              alignment: Alignment.center,
              child: Text.rich(
                TextSpan(
                  children: EmojiTextParser.parse(
                    selectedReaction,
                    emojiSize: 28,
                    animateEmoji: false,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Выбранная реакция',
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Нажмите, чтобы выбрать любой эмодзи',
                    style: AppText.lowTextStyle.copyWith(
                      color: AppColors.greyple,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              CupertinoIcons.chevron_right,
              color: AppColors.iconGrey,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetsGrid(BuildContext context, String selectedReaction) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: quickPresets.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        mainAxisExtent: 58,
      ),
      itemBuilder: (context, index) {
        final token = quickPresets[index];
        final isSelected = token == selectedReaction;
        return GestureDetector(
          key: ValueKey('double_tap_preset_$token'),
          onTap: () => context.read<ThemeCubit>().setDoubleTapReaction(token),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.accent.withValues(alpha: 0.2)
                  : AppColors.actionGrey,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected ? AppColors.accent : AppColors.divider,
                width: isSelected ? 1.5 : 0.8,
              ),
            ),
            alignment: Alignment.center,
            child: Text.rich(
              TextSpan(
                children: EmojiTextParser.parse(
                  token,
                  emojiSize: 26,
                  animateEmoji: false,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
