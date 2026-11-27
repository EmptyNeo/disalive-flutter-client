enum MessageFormat {
  bold,
  italic,
  underline,
  strike,
  quote,
  code,
  spoiler,
  link,
  date,
}

class MessageTextRange {
  const MessageTextRange(this.start, this.end, this.format, [this.data]);
  final int start;
  final int end;
  final MessageFormat format;
  final String? data;
}

class FormattedMessage {
  const FormattedMessage(this.text, this.ranges);
  final String text;
  final List<MessageTextRange> ranges;
}

/// Formatting is stored as text markers in the existing message field.
class MessageFormatting {
  static FormattedMessage parse(String source) => _parseMarkdown(source);

  static FormattedMessage _parseMarkdown(String source) {
    final buffer = StringBuffer();
    final ranges = <MessageTextRange>[];
    final datePattern = RegExp(r'^<t:(\d+):([tTdDfFR])>');
    final linkPattern = RegExp(r'^\[([^\]]+)\]\((https?://[^\s)]+)\)');
    final nextFormat = RegExp(r'\s(?=(?:\*\*|\*|__|~~|`|\|\||\[|<t:\d+:))');
    const marks = <String, MessageFormat>{
      '**': MessageFormat.bold,
      '__': MessageFormat.underline,
      '~~': MessageFormat.strike,
      '||': MessageFormat.spoiler,
      '`': MessageFormat.code,
      '*': MessageFormat.italic,
      '_': MessageFormat.italic,
      '~': MessageFormat.strike,
    };

    int closing(String line, String mark, int from) {
      var at = line.indexOf(mark, from);
      while (at >= 0) {
        if (at > 0 && line[at - 1] == r'\') {
          at = line.indexOf(mark, at + mark.length);
          continue;
        }
        if (at > from && !RegExp(r'\s').hasMatch(line[at - 1])) {
          return at;
        }
        at = line.indexOf(mark, at + mark.length);
      }
      return -1;
    }

    void inline(String line) {
      var i = 0;
      while (i < line.length) {
        if (line[i] == r'\' && i + 1 < line.length) {
          buffer.write(line[i + 1]);
          i += 2;
          continue;
        }
        final rest = line.substring(i);
        final date = datePattern.firstMatch(rest);
        if (date != null) {
          final unix = int.tryParse(date.group(1)!);
          if (unix != null) {
            final dateTime = DateTime.fromMillisecondsSinceEpoch(unix * 1000);
            String pad(int n) => n.toString().padLeft(2, '0');
            final start = buffer.length;
            buffer.write(
              '${pad(dateTime.day)}.${pad(dateTime.month)}.${dateTime.year} '
              '${pad(dateTime.hour)}:${pad(dateTime.minute)}',
            );
            ranges.add(
              MessageTextRange(
                start,
                buffer.length,
                MessageFormat.date,
                DateTime.fromMillisecondsSinceEpoch(
                  unix * 1000,
                  isUtc: true,
                ).toIso8601String(),
              ),
            );
            i += date.group(0)!.length;
            continue;
          }
        }
        if (rest.startsWith('> ') &&
            (i == 0 || RegExp(r'\s').hasMatch(line[i - 1]))) {
          final remaining = rest.substring(2);
          final next = nextFormat.firstMatch(remaining);
          final quote = next == null
              ? remaining
              : remaining.substring(0, next.start);
          if (quote.trim().isNotEmpty) {
            final start = buffer.length;
            inline(quote);
            ranges.add(
              MessageTextRange(start, buffer.length, MessageFormat.quote),
            );
            i += 2 + quote.length;
            continue;
          }
        }
        final link = linkPattern.firstMatch(rest);
        if (link != null) {
          final start = buffer.length;
          buffer.write(link.group(1)!);
          ranges.add(
            MessageTextRange(
              start,
              buffer.length,
              MessageFormat.link,
              link.group(2),
            ),
          );
          i += link.group(0)!.length;
          continue;
        }
        var matched = false;
        for (final entry in marks.entries) {
          final mark = entry.key;
          if (!rest.startsWith(mark) || i + mark.length >= line.length) {
            continue;
          }
          if (mark.startsWith('_') &&
              i > 0 &&
              RegExp(r'[\w]').hasMatch(line[i - 1])) {
            continue;
          }
          if (RegExp(r'\s').hasMatch(line[i + mark.length])) continue;
          final end = closing(line, mark, i + mark.length);
          if (end < 0) continue;
          final start = buffer.length;
          if (entry.value == MessageFormat.code) {
            buffer.write(line.substring(i + mark.length, end));
          } else {
            inline(line.substring(i + mark.length, end));
          }
          if (buffer.length > start) {
            ranges.add(MessageTextRange(start, buffer.length, entry.value));
          }
          i = end + mark.length;
          matched = true;
          break;
        }
        if (matched) continue;
        buffer.write(line[i]);
        i++;
      }
    }

    final lines = source.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (i > 0) buffer.write('\n');
      final line = lines[i];
      final quoted = line.startsWith('> ');
      final start = buffer.length;
      inline(quoted ? line.substring(2) : line);
      if (quoted && buffer.length > start) {
        ranges.add(MessageTextRange(start, buffer.length, MessageFormat.quote));
      }
    }
    return FormattedMessage(buffer.toString(), ranges);
  }

  /// New mobile messages use text markers; the backend stores this string as is.
  static String serializeMarkdown(String text, List<MessageTextRange> ranges) {
    if (ranges.isEmpty) return text;
    final points = <int>{0, text.length};
    for (final r in ranges) {
      points.addAll([r.start, r.end]);
    }
    final sorted = points.toList()..sort();
    final out = StringBuffer();
    var opened = <MessageTextRange>[];
    var lineStart = true;
    for (var i = 0; i < sorted.length - 1; i++) {
      final start = sorted[i];
      final end = sorted[i + 1];
      if (start < 0 || end > text.length || start == end) continue;
      final active =
          ranges.where((r) => r.start <= start && r.end >= end).toList()..sort(
            (a, b) => a.format == MessageFormat.quote
                ? -1
                : b.format == MessageFormat.quote
                ? 1
                : a.format.index.compareTo(b.format.index),
          );
      var common = 0;
      while (common < opened.length &&
          common < active.length &&
          identical(opened[common], active[common])) {
        common++;
      }
      for (final r in opened.skip(common).toList().reversed) {
        out.write(_markdownClose(r));
      }
      if (opened.any((r) => r.format == MessageFormat.quote) &&
          !active.any((r) => r.format == MessageFormat.quote) &&
          !lineStart &&
          !ranges.any(
            (r) =>
                r.format != MessageFormat.quote &&
                r.start >= start &&
                text.substring(start, r.start).trim().isEmpty,
          )) {
        out.write('\n');
        lineStart = true;
      }
      if (active.any((r) => r.format == MessageFormat.quote) &&
          !opened.any((r) => r.format == MessageFormat.quote)) {
        if (!lineStart &&
            start > 0 &&
            !RegExp(r'\s').hasMatch(text[start - 1])) {
          out.write(' ');
        }
        out.write('> ');
        lineStart = false;
      }
      for (final r in active.skip(common)) {
        out.write(_markdownOpen(r));
      }
      if (active.any((r) => r.format == MessageFormat.date)) {
        lineStart = false;
        opened = active;
        continue;
      }
      for (final unit in text.substring(start, end).split('')) {
        if (lineStart && active.any((r) => r.format == MessageFormat.quote)) {
          out.write('> ');
          lineStart = false;
        }
        if (unit == '\n') {
          out.write(unit);
          lineStart = true;
        } else {
          final protected = active.any(
            (r) =>
                r.format == MessageFormat.code ||
                r.format == MessageFormat.link ||
                r.format == MessageFormat.date,
          );
          if (!protected && r'\*_~`|[]()'.contains(unit)) out.write(r'\');
          out.write(unit);
          lineStart = false;
        }
      }
      opened = active;
    }
    for (final r in opened.reversed) {
      out.write(_markdownClose(r));
    }
    return out.toString();
  }

  static String _markdownOpen(MessageTextRange r) => switch (r.format) {
    MessageFormat.bold => '**',
    MessageFormat.italic => '*',
    MessageFormat.underline => '__',
    MessageFormat.strike => '~~',
    MessageFormat.quote => '',
    MessageFormat.code => '`',
    MessageFormat.spoiler => '||',
    MessageFormat.link => '[',
    MessageFormat.date =>
      '<t:${(DateTime.tryParse(r.data ?? '')?.millisecondsSinceEpoch ?? 0) ~/ 1000}:f>',
  };

  static String _markdownClose(MessageTextRange r) => switch (r.format) {
    MessageFormat.bold => '**',
    MessageFormat.italic => '*',
    MessageFormat.underline => '__',
    MessageFormat.strike => '~~',
    MessageFormat.quote => '',
    MessageFormat.code => '`',
    MessageFormat.spoiler => '||',
    MessageFormat.link => '](${r.data})',
    MessageFormat.date => '',
  };

  static String plainText(String source, {bool hideSpoilers = false}) {
    final parsed = parse(source);
    if (!hideSpoilers) return parsed.text;
    final hidden = List<bool>.filled(parsed.text.length, false);
    for (final range in parsed.ranges.where(
      (r) => r.format == MessageFormat.spoiler,
    )) {
      for (var i = range.start; i < range.end; i++) {
        hidden[i] = true;
      }
    }
    final out = StringBuffer();
    for (var i = 0; i < parsed.text.length; i++) {
      if (!hidden[i]) {
        out.write(parsed.text[i]);
      } else if (i == 0 || !hidden[i - 1]) {
        out.write('[Скрытый текст]');
      }
    }
    return out.toString();
  }
}
