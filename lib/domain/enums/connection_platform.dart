import 'package:flutter/cupertino.dart';

enum ConnectionPlatform {
  youtube('youtube', 'YouTube', Color(0xFFFF0000)),
  twitch('twitch', 'Twitch', Color(0xFF9146FF)),
  telegram('telegram', 'Telegram', Color(0xFF26A5E4)),
  vk('vk', 'ВКонтакте', Color(0xFF0077FF)),
  github('github', 'GitHub', Color(0xFF24292F)),
  steam('steam', 'Steam', Color(0xFF1B2838)),
  spotify('spotify', 'Spotify', Color(0xFF1DB954)),
  boosty('boosty', 'Boosty', Color(0xFFF15F2C)),
  x('x', 'X', Color(0xFF0F1419)),
  tiktok('tiktok', 'TikTok', Color(0xFFFE2C55)),
  kick('kick', 'Kick', Color(0xFF53FC18)),
  reddit('reddit', 'Reddit', Color(0xFFFF4500)),
  roblox('roblox', 'Roblox', Color(0xFF393B3D)),
  epicGames('epic_games', 'Epic Games', Color(0xFF313131)),
  playstation('playstation', 'PlayStation', Color(0xFF0070D1)),
  xbox('xbox', 'Xbox', Color(0xFF107C10)),
  unknown('unknown', 'Аккаунт', Color(0xFF5865F2));

  const ConnectionPlatform(this.value, this.label, this.brandColor);

  final String value;
  final String label;
  final Color brandColor;

  static const List<ConnectionPlatform> supported = [
    ConnectionPlatform.youtube,
    ConnectionPlatform.twitch,
    ConnectionPlatform.telegram,
    ConnectionPlatform.vk,
    ConnectionPlatform.github,
    ConnectionPlatform.steam,
    ConnectionPlatform.spotify,
    ConnectionPlatform.boosty,
    ConnectionPlatform.x,
    ConnectionPlatform.tiktok,
    ConnectionPlatform.kick,
    ConnectionPlatform.reddit,
    ConnectionPlatform.roblox,
    ConnectionPlatform.epicGames,
    ConnectionPlatform.playstation,
    ConnectionPlatform.xbox,
  ];

  static ConnectionPlatform fromString(String? raw) {
    final normalized = raw?.trim().toLowerCase() ?? '';
    if (normalized.isEmpty) return ConnectionPlatform.unknown;
    for (final item in ConnectionPlatform.supported) {
      if (item.value == normalized) return item;
    }
    return ConnectionPlatform.unknown;
  }
}
