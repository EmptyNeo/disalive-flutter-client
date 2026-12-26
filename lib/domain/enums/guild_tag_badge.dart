import 'package:disalive/data/network/domain.dart';

enum GuildTagBadge {
  shield('shield', 'Щит'),
  crown('crown', 'Корона'),
  flame('flame', 'Пламя'),
  bolt('bolt', 'Молния'),
  star('star', 'Звезда'),
  sword('sword', 'Меч'),
  heart('heart', 'Сердце'),
  leaf('leaf', 'Лист'),
  moon('moon', 'Луна'),
  gem('gem', 'Кристалл'),
  paw('paw', 'Лапа'),
  rocket('rocket', 'Ракета'),
  skull('skull', 'Череп'),
  music('music', 'Музыка'),
  gamepad('gamepad', 'Геймпад'),
  code('code', 'Код');

  const GuildTagBadge(this.value, this.label);

  final String value;
  final String label;

  String get resourcePath => '/resources/guild-tags/$value.svg';

  String get imageUrl => Domain.resolveImageUrl(resourcePath);

  static GuildTagBadge fromString(String? raw) {
    final normalized = raw?.trim().toLowerCase() ?? '';
    if (normalized.isEmpty) return GuildTagBadge.shield;
    for (final badge in GuildTagBadge.values) {
      if (badge.value == normalized) return badge;
    }
    return GuildTagBadge.shield;
  }
}
