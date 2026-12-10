import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/message_additional_data.dart';
import 'package:disalive/presentation/widgets/winter/winter_frost_decorator.dart';
import 'package:flutter/cupertino.dart';

class BotReplyKeyboardView extends StatelessWidget {
  const BotReplyKeyboardView({
    super.key,
    required this.keyboard,
    required this.enabled,
    required this.onButtonTap,
  });

  final BotReplyKeyboardData keyboard;
  final bool enabled;
  final ValueChanged<String> onButtonTap;

  @override
  Widget build(BuildContext context) {
    if (!keyboard.hasButtons) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: WinterFrostDecorator(
        borderRadius: BorderRadius.circular(18),
        showSnowCap: false,
        showFrost: true,
        frostIntensity: 0.75,
        child: Container(
          key: const ValueKey('bot_reply_keyboard'),
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(maxHeight: 200),
          decoration: BoxDecoration(
            color: AppColors.mainBackground.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.white.withValues(alpha: 0.08)),
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var r = 0; r < keyboard.rows.length; r++) ...[
                  if (r > 0) const SizedBox(height: 6),
                  Row(
                    children: [
                      for (var c = 0; c < keyboard.rows[r].length; c++) ...[
                        if (c > 0) const SizedBox(width: 6),
                        Expanded(
                          child: CupertinoButton(
                            key: ValueKey('bot_reply_btn_${r}_$c'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            minimumSize: const Size(0, 40),
                            color: AppColors.lightGrey,
                            borderRadius: BorderRadius.circular(12),
                            onPressed: enabled
                                ? () => onButtonTap(keyboard.rows[r][c].text)
                                : null,
                            child: Text(
                              keyboard.rows[r][c].text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: AppText.mediumTextStyle.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
