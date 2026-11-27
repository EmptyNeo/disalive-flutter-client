import 'package:disalive/domain/models/ui/action_item.dart';
import 'package:disalive/domain/services/message_formatting.dart';
import 'package:disalive/presentation/widgets/action_bottom_sheet.dart';
import 'package:disalive/presentation/widgets/app_date_time_picker_sheet.dart';
import 'package:disalive/presentation/widgets/app_text_input_sheet.dart';
import 'package:disalive/presentation/widgets/message_editing_controller.dart';
import 'package:flutter/cupertino.dart';

class MessageFormattingMenu {
  static const labels = <MessageFormat, String>{
    MessageFormat.bold: 'Жирный',
    MessageFormat.italic: 'Курсив',
    MessageFormat.underline: 'Подчёркнутый',
    MessageFormat.strike: 'Зачёркнутый',
    MessageFormat.quote: 'Цитата',
    MessageFormat.code: 'Моноширинный',
    MessageFormat.spoiler: 'Скрытый',
    MessageFormat.link: 'Добавить ссылку',
    MessageFormat.date: 'Дата',
  };

  static Widget toolbar(
    BuildContext context,
    EditableTextState state,
    TextEditingController controller,
  ) {
    return CupertinoAdaptiveTextSelectionToolbar.buttonItems(
      anchors: state.contextMenuAnchors,
      buttonItems: [
        if (controller is MessageEditingController &&
            !controller.selection.isCollapsed)
          ContextMenuButtonItem(
            label: 'Форматирование',
            onPressed: () {
              final selection = controller.selection;
              state.hideToolbar();
              show(state.context, controller, selection: selection);
            },
          ),
        ...state.contextMenuButtonItems,
      ],
    );
  }

  static Future<void> show(
    BuildContext context,
    MessageEditingController controller, {
    TextSelection? selection,
  }) {
    final selectedRange = selection ?? controller.selection;
    return ActionBottomSheet.show(
      context,
      title: 'Форматирование',
      actions: [
        for (final entry in labels.entries)
          ActionItem(
            icon: _icon(entry.key),
            label: entry.value,
            onTap: () async {
              if (!context.mounted) return;
              await apply(
                context,
                controller,
                entry.key,
                selection: selectedRange,
              );
            },
          ),
      ],
    );
  }

  static IconData _icon(MessageFormat format) => switch (format) {
    MessageFormat.bold => CupertinoIcons.bold,
    MessageFormat.italic => CupertinoIcons.italic,
    MessageFormat.underline => CupertinoIcons.underline,
    MessageFormat.strike => CupertinoIcons.strikethrough,
    MessageFormat.quote => CupertinoIcons.text_quote,
    MessageFormat.code => CupertinoIcons.chevron_left_slash_chevron_right,
    MessageFormat.spoiler => CupertinoIcons.eye_slash,
    MessageFormat.link => CupertinoIcons.link,
    MessageFormat.date => CupertinoIcons.calendar,
  };

  static Future<void> apply(
    BuildContext context,
    MessageEditingController controller,
    MessageFormat format, {
    TextSelection? selection,
  }) async {
    final selectedRange = selection ?? controller.selection;
    if (format == MessageFormat.link) {
      final url = await AppTextInputSheet.show(
        context,
        title: 'Добавить ссылку',
        placeholder: 'https://example.com',
        actionLabel: 'Добавить',
        maxLength: 2048,
        keyboardType: TextInputType.url,
        validator: (value) {
          final uri = Uri.tryParse(value);
          if (uri == null ||
              !['http', 'https'].contains(uri.scheme) ||
              uri.host.isEmpty) {
            return 'Введите ссылку http или https';
          }
          return null;
        },
      );
      if (!context.mounted || url == null) return;
      controller.toggleFormat(format, data: url, selectedRange: selectedRange);
    } else if (format == MessageFormat.date) {
      final chosen = await AppDateTimePickerSheet.show(context);
      if (!context.mounted || chosen == null) return;
      controller.insertDate(chosen, selectedRange: selectedRange);
    } else {
      controller.toggleFormat(format, selectedRange: selectedRange);
    }
  }
}
