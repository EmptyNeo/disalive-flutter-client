enum ServerEventLocationType {
  voice('voice', 'Голосовой канал'),
  external('external', 'В другом месте');

  const ServerEventLocationType(this.value, this.label);

  final String value;
  final String label;

  static ServerEventLocationType fromString(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final item in values) {
      if (item.value == normalized) return item;
    }
    return ServerEventLocationType.external;
  }
}
