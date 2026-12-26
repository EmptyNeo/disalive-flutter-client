enum ServerEventRecurrence {
  none('none', 'Не повторяется'),
  daily('daily', 'Ежедневно'),
  weekly('weekly', 'Еженедельно'),
  biweekly('biweekly', 'Раз в две недели'),
  monthly('monthly', 'Ежемесячно'),
  yearly('yearly', 'Ежегодно');

  const ServerEventRecurrence(this.value, this.label);

  final String value;
  final String label;

  static ServerEventRecurrence fromString(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final item in values) {
      if (item.value == normalized) return item;
    }
    return ServerEventRecurrence.none;
  }
}
