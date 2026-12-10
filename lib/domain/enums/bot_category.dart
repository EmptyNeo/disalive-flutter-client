enum BotCategory {
  games('GAMES', 'Игры'),
  entertainment('ENTERTAINMENT', 'Развлечения'),
  moderation('MODERATION', 'Модерация и инструменты'),
  social('SOCIAL', 'Общение'),
  utilities('UTILITIES', 'Утилиты');

  final String value;
  final String label;

  const BotCategory(this.value, this.label);

  static BotCategory fromString(String? value) {
    final normalized = value?.trim().toUpperCase();
    return BotCategory.values.firstWhere(
      (category) => category.value == normalized,
      orElse: () => BotCategory.utilities,
    );
  }
}
