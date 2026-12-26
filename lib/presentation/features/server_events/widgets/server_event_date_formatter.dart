class ServerEventDateFormatter {
  static const List<String> _shortMonths = [
    'янв.',
    'фев.',
    'мар.',
    'апр.',
    'мая',
    'июн.',
    'июл.',
    'авг.',
    'сен.',
    'окт.',
    'ноя.',
    'дек.',
  ];

  static String _pad(int v) => v.toString().padLeft(2, '0');

  static String formatTime(DateTime dt) => '${_pad(dt.hour)}:${_pad(dt.minute)}';

  static String formatDateTime(DateTime dt, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final targetDay = DateTime(dt.year, dt.month, dt.day);
    final diffDays = targetDay.difference(today).inDays;

    if (diffDays == 0) {
      return 'Сегодня в ${formatTime(dt)}';
    }
    if (diffDays == 1) {
      return 'Завтра в ${formatTime(dt)}';
    }
    if (diffDays == -1) {
      return 'Вчера в ${formatTime(dt)}';
    }

    final month = _shortMonths[dt.month - 1];
    final yearPart = dt.year == reference.year ? '' : ' ${dt.year}';
    return '${dt.day} $month$yearPart в ${formatTime(dt)}';
  }

  static String formatRange(DateTime startsAt, DateTime? endsAt, {DateTime? now}) {
    final startStr = formatDateTime(startsAt, now: now);
    if (endsAt == null) return startStr;

    final sameDay =
        startsAt.year == endsAt.year &&
        startsAt.month == endsAt.month &&
        startsAt.day == endsAt.day;
    if (sameDay) {
      return '$startStr – ${formatTime(endsAt)}';
    }
    return '$startStr – ${formatDateTime(endsAt, now: now)}';
  }
}
