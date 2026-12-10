import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/bot_chat_commands.dart';
import 'package:flutter/cupertino.dart';

class BotCommandsPopover extends StatelessWidget {
  const BotCommandsPopover({
    super.key,
    required this.commands,
    required this.onSelect,
  });

  final List<BotCommand> commands;
  final ValueChanged<BotCommand> onSelect;

  @override
  Widget build(BuildContext context) {
    if (commands.isEmpty) return const SizedBox.shrink();

    return Container(
      key: const ValueKey('bot_commands_popover'),
      margin: const EdgeInsets.only(bottom: 6),
      constraints: const BoxConstraints(maxHeight: 224),
      decoration: BoxDecoration(
        color: AppColors.lightGrey,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.08)),
      ),
      child: ListView.builder(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 5),
        itemCount: commands.length,
        itemBuilder: (context, index) {
          final item = commands[index];
          return CupertinoButton(
            key: ValueKey('bot_command_item_${item.command}'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            minimumSize: Size.zero,
            onPressed: () => onSelect(item),
            child: Row(
              children: [
                Text(
                  '/${item.command}',
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.blurple,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (item.description.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.lowTextStyle.copyWith(
                        color: AppColors.greyple,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
