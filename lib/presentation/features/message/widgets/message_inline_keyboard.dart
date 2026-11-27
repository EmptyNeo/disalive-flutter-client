import 'package:disalive/domain/models/message_additional_data.dart';
import 'package:disalive/presentation/features/message/bloc/message_bloc.dart';
import 'package:disalive/presentation/features/message/widgets/message_inline_keyboard_item.dart';
import 'package:flutter/cupertino.dart';

class MessageInlineKeyboard extends StatelessWidget {
  const MessageInlineKeyboard({
    super.key,
    required this.messageId,
    required this.chatId,
    required this.rows,
    required this.messageBloc,
  });

  final int messageId;
  final int chatId;
  final List<BotInlineKeyboardRow> rows;
  final MessageBloc messageBloc;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final row in rows) ...[
        if (row != rows.first) const SizedBox(height: 5),
        Row(
          children: [
            for (final button in row.buttons) ...[
              if (button != row.buttons.first) const SizedBox(width: 5),
              Expanded(
                child: MessageInlineKeyboardItem(
                  messageId: messageId,
                  chatId: chatId,
                  data: button,
                  messageBloc: messageBloc,
                ),
              ),
            ],
          ],
        ),
      ],
    ],
  );
}
