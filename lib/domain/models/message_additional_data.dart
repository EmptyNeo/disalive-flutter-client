import 'dart:convert';
import 'package:disalive/domain/models/poll.dart';

class BotInlineButtonData {
  const BotInlineButtonData({
    required this.row,
    required this.button,
    required this.text,
    required this.callbackData,
  });

  final int row;
  final int button;
  final String text;
  final String callbackData;
}

class BotInlineKeyboardRow {
  const BotInlineKeyboardRow(this.index, this.buttons);

  final int index;
  final List<BotInlineButtonData> buttons;
}

class MessageAdditionalData {
  const MessageAdditionalData(this.raw, this.inlineKeyboard);

  final Map<String, dynamic> raw;
  Poll? get poll => raw['poll'] is Map
      ? Poll(raw: Map<String, dynamic>.from(raw['poll'] as Map))
      : null;
  final List<BotInlineKeyboardRow> inlineKeyboard;

  static MessageAdditionalData? parse(Object? value) {
    if (value == null) return null;
    Object? decoded = value;
    if (decoded is String) {
      try {
        decoded = jsonDecode(decoded);
      } catch (_) {
        return null;
      }
    }
    if (decoded is! Map) return null;
    final raw = Map<String, dynamic>.from(decoded);
    final keyboard = raw['inlineKeyboard'];
    final rows = <BotInlineKeyboardRow>[];
    if (keyboard is List) {
      for (
        var rowIndex = 0;
        rowIndex < keyboard.length && rowIndex < 5;
        rowIndex++
      ) {
        final row = keyboard[rowIndex];
        if (row is! List) continue;
        final buttons = <BotInlineButtonData>[];
        for (
          var buttonIndex = 0;
          buttonIndex < row.length && buttonIndex < 5;
          buttonIndex++
        ) {
          final entry = row[buttonIndex];
          if (entry is! Map ||
              entry['text'] is! String ||
              entry['callbackData'] is! String) {
            continue;
          }
          buttons.add(
            BotInlineButtonData(
              row: rowIndex,
              button: buttonIndex,
              text: entry['text'] as String,
              callbackData: entry['callbackData'] as String,
            ),
          );
        }
        if (buttons.isNotEmpty) {
          rows.add(BotInlineKeyboardRow(rowIndex, buttons));
        }
      }
    }
    return MessageAdditionalData(raw, rows);
  }

  Map<String, dynamic> toMap() => raw;
}
