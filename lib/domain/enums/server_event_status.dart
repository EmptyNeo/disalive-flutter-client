enum ServerEventStatus {
  scheduled('scheduled'),
  active('active'),
  completed('completed'),
  canceled('canceled');

  const ServerEventStatus(this.value);

  final String value;

  static ServerEventStatus fromString(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final item in values) {
      if (item.value == normalized) return item;
    }
    return ServerEventStatus.scheduled;
  }
}
