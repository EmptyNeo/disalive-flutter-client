import 'package:flutter/material.dart';
import 'package:disalive/domain/services/emojis_handler.dart';
import 'package:disalive/presentation/widgets/emoji_widget.dart'; // Проверь путь к твоему EmojiWidget
import 'package:disalive/presentation/widgets/emoji_token.dart';

class EmojiTextParser {
  static List<InlineSpan> parse(
    String text, {
    TextStyle? baseTextStyle,
    double emojiSize = 20,
    bool animateEmoji = true,
  }) {
    final List<InlineSpan> spans = [];
    final regex = RegExp(
      r'\[([a-zA-Z0-9_]+):(\d+)\]|:((server_[a-z]+/)?[a-zA-Z0-9_-]+):',
    );
    int lastMatchEnd = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > lastMatchEnd) {
        spans.add(
          TextSpan(
            text: text.substring(lastMatchEnd, match.start),
            style: baseTextStyle,
          ),
        );
      }

      final token = match.group(0)!;
      final namedCategory = match.group(4)?.replaceFirst('/', '');
      final category = match.group(1) ?? namedCategory ?? '';
      final id =
          match.group(2) ??
          (namedCategory == null
              ? ''
              : token.substring(category.length + 2, token.length - 1));

      // Синхронный поиск (работает мгновенно, так как это Map lookup)
      final emojiDef = EmojisHandler.instance.getEmojiByName(token);
      final sheetData = emojiDef == null
          ? null
          : EmojisHandler.instance.getSheetDataByCategory(
              emojiDef.categoryName ?? category,
            );

      if (category.startsWith('server_')) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: EmojiToken(
              category: category,
              id: id,
              token: match.group(0)!,
              size: emojiSize,
              style: baseTextStyle,
              animate: animateEmoji,
            ),
          ),
        );
      } else if (emojiDef != null && sheetData != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            // Выравнивание по центру строки
            child: EmojiWidget(
              emoji: emojiDef,
              sheetData: sheetData,
              size: emojiSize,
              animate: animateEmoji,
            ),
          ),
        );
      } else {
        // Если эмодзи не найден, показываем исходный текст
        spans.add(TextSpan(text: match.group(0), style: baseTextStyle));
      }
      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < text.length) {
      spans.add(
        TextSpan(text: text.substring(lastMatchEnd), style: baseTextStyle),
      );
    }

    return spans;
  }
}
