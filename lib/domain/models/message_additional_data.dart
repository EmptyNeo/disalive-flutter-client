import 'dart:convert';
import 'package:disalive/domain/models/poll.dart';
import 'package:equatable/equatable.dart';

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

class BotReplyKeyboardButton extends Equatable {
  const BotReplyKeyboardButton({required this.text});

  final String text;

  @override
  List<Object?> get props => [text];
}

class BotReplyKeyboardData extends Equatable {
  const BotReplyKeyboardData({
    this.rows = const [],
    this.oneTime = false,
    this.placeholder,
    this.remove = false,
  });

  const BotReplyKeyboardData.remove()
    : rows = const [],
      oneTime = false,
      placeholder = null,
      remove = true;

  final List<List<BotReplyKeyboardButton>> rows;
  final bool oneTime;
  final String? placeholder;
  final bool remove;

  bool get hasButtons => !remove && rows.isNotEmpty;

  static BotReplyKeyboardData? parse(Object? raw) {
    if (raw == null) return null;
    if (raw is! Map && raw is! List) return null;

    if (raw is Map && raw['remove'] == true) {
      return const BotReplyKeyboardData.remove();
    }

    final dynamic rawRows = raw is List ? raw : (raw as Map)['keyboard'];
    if (rawRows is! List || rawRows.isEmpty) {
      return const BotReplyKeyboardData.remove();
    }

    final cleanRows = <List<BotReplyKeyboardButton>>[];
    for (final row in rawRows) {
      if (row is! List) continue;
      final buttons = <BotReplyKeyboardButton>[];
      for (final btn in row) {
        final rawText = btn is String
            ? btn
            : btn is Map
            ? btn['text']
            : null;
        if (rawText is String) {
          final trimmed = rawText.trim();
          if (trimmed.isNotEmpty) {
            buttons.add(BotReplyKeyboardButton(text: trimmed));
          }
        }
      }
      if (buttons.isNotEmpty) {
        cleanRows.add(buttons);
      }
    }

    if (cleanRows.isEmpty) {
      return const BotReplyKeyboardData.remove();
    }

    final rawPlaceholder = raw is Map ? raw['placeholder'] : null;
    final placeholder =
        rawPlaceholder is String && rawPlaceholder.trim().isNotEmpty
        ? rawPlaceholder.trim()
        : null;

    return BotReplyKeyboardData(
      rows: cleanRows,
      oneTime: raw is Map && raw['oneTime'] == true,
      placeholder: placeholder,
    );
  }

  @override
  List<Object?> get props => [rows, oneTime, placeholder, remove];
}

class MessageAdditionalData {
  const MessageAdditionalData(
    this.raw,
    this.inlineKeyboard, {
    this.replyKeyboard,
  });

  final Map<String, dynamic> raw;
  Poll? get poll => raw['poll'] is Map
      ? Poll(raw: Map<String, dynamic>.from(raw['poll'] as Map))
      : null;
  final List<BotInlineKeyboardRow> inlineKeyboard;
  final BotReplyKeyboardData? replyKeyboard;

  static MessageAdditionalData? parse(
    Object? value, {
    Object? fallbackReplyKeyboard,
  }) {
    if (value == null && fallbackReplyKeyboard == null) return null;
    Object? decoded = value;
    if (decoded is String) {
      try {
        decoded = jsonDecode(decoded);
      } catch (_) {
        decoded = null;
      }
    }
    final raw = decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : <String, dynamic>{};
    if (decoded is! Map && fallbackReplyKeyboard == null) return null;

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

    final rawReplyKeyboard = raw.containsKey('replyKeyboard')
        ? raw['replyKeyboard']
        : fallbackReplyKeyboard;
    final replyKeyboard = BotReplyKeyboardData.parse(rawReplyKeyboard);

    return MessageAdditionalData(raw, rows, replyKeyboard: replyKeyboard);
  }

  Map<String, dynamic> toMap() => raw;
}
