import 'package:disalive/domain/models/emojis/emoji_data.dart';

class EmojiDefinition {
  final String id;
  final String? categoryName;
  final List<EmojiFrame> frames;
  final String? spritePath;
  final String? name;
  final List<String> tags;
  final double? frameWidth;
  final double? frameHeight;
  final double? sheetWidth;
  final double? sheetHeight;
  final int? fps;
  final bool loop;

  EmojiDefinition({
    required this.id,
    this.categoryName,
    required this.frames,
    this.spritePath,
    this.name,
    this.tags = const [],
    this.frameWidth,
    this.frameHeight,
    this.sheetWidth,
    this.sheetHeight,
    this.fps,
    this.loop = true,
  });

  bool get isAnimated => frames.length > 1;

  String get token {
    final emojiName = name;
    final category = categoryName;
    if (emojiName != null && RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(emojiName)) {
      return category != null && category.startsWith('server_')
          ? ':$category/$emojiName:'
          : ':$emojiName:';
    }
    return '[$category:$id]';
  }
}
