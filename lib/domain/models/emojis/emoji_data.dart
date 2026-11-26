class EmojiFrame {
  final double x;
  final double y;
  final String? name;
  final List<String> tags;

  EmojiFrame({
    required this.x,
    required this.y,
    this.name,
    this.tags = const [],
  });

  factory EmojiFrame.fromJson(Map<String, dynamic> json) {
    return EmojiFrame(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      name: json['name'] as String?,
      tags: (json['tags'] as List?)?.whereType<String>().toList() ?? const [],
    );
  }
}
