import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/message_additional_data.dart';
import 'package:disalive/presentation/features/message/bloc/message_bloc.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class MessageInlineKeyboardItem extends StatefulWidget {
  const MessageInlineKeyboardItem({
    super.key,
    required this.messageId,
    required this.chatId,
    required this.data,
    required this.messageBloc,
  });

  final int messageId;
  final int chatId;
  final BotInlineButtonData data;
  final MessageBloc messageBloc;

  @override
  State<MessageInlineKeyboardItem> createState() =>
      _MessageInlineKeyboardItemState();
}

class _MessageInlineKeyboardItemState extends State<MessageInlineKeyboardItem> {
  String get _key =>
      botButtonPressKey(widget.messageId, widget.data.row, widget.data.button);

  @override
  Widget build(BuildContext context) => BlocConsumer<MessageBloc, MessageState>(
    bloc: widget.messageBloc,
    listenWhen: (previous, current) => _result(previous) != _result(current),
    listener: (context, state) {
      final result = _result(state);
      if (result?.status == BotButtonPressStatus.failure) {
        CustomToast.open(
          context: context,
          message: result?.error ?? 'Не удалось нажать кнопку',
        );
      }
    },
    builder: (context, state) {
      final pending = _result(state)?.status == BotButtonPressStatus.pending;
      return CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        minimumSize: const Size(0, 34),
        borderRadius: BorderRadius.circular(8),
        color: AppColors.blurple.withValues(alpha: 0.22),
        onPressed: pending
            ? null
            : () => widget.messageBloc.add(
                PressBotButton(
                  chatId: widget.chatId,
                  messageId: widget.messageId,
                  row: widget.data.row,
                  button: widget.data.button,
                ),
              ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (pending) ...[
              const CupertinoActivityIndicator(radius: 7),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                widget.data.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppText.lowTextStyle.copyWith(color: AppColors.white),
              ),
            ),
          ],
        ),
      );
    },
  );

  BotButtonPressResult? _result(MessageState state) =>
      state is MessageLoaded && state.chatId == widget.chatId
      ? state.botButtonPresses[_key]
      : null;
}
