import 'package:disalive/domain/services/message_formatting.dart';
import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/presentation/features/chat/user_mention.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/widgets/emoji_text_editing_controller.dart';
import 'package:flutter/cupertino.dart';

class MessageEditingController extends EmojiTextEditingController {
  List<MessageTextRange> _ranges = [];
  final List<_RoleRange> _roleRanges = [];
  Map<int, String> _roleNames = {};
  List<MessageTextRange> get ranges => List.unmodifiable(_ranges);
  String get formattedText {
    var raw = text;
    var formats = List<MessageTextRange>.of(_ranges);
    for (final role in _roleRanges.reversed) {
      final token = '<@&${role.id}>';
      raw = raw.replaceRange(role.start, role.end, token);
      final delta = token.length - (role.end - role.start);
      formats = [
        for (final range in formats)
          MessageTextRange(
            range.start >= role.end
                ? range.start + delta
                : range.start > role.start
                ? role.start
                : range.start,
            range.end >= role.end
                ? range.end + delta
                : range.end > role.start
                ? role.start + token.length
                : range.end,
            range.format,
            range.data,
          ),
      ];
    }
    return MessageFormatting.serializeMarkdown(raw, formats);
  }

  void setKnownRoles(Iterable<RoleMember> roles) {
    _roleNames = {
      for (final role in roles)
        if (role.id != null && role.id! > 0) role.id!: role.mentionLabel,
    };
    _expandRoleTokens();
    for (final role in List<_RoleRange>.of(_roleRanges).reversed) {
      final label = '@${_roleNames[role.id] ?? 'роль'}';
      if (text.substring(role.start, role.end) == label) continue;
      _roleRanges.remove(role);
      value = TextEditingValue(
        text: text.replaceRange(role.start, role.end, label),
        selection: TextSelection.collapsed(offset: role.start + label.length),
      );
      _roleRanges.add(
        _RoleRange(role.start, role.start + label.length, role.id),
      );
      _roleRanges.sort((a, b) => a.start.compareTo(b.start));
    }
  }

  void insertRole(UserMentionQuery query, RoleMember role) {
    final id = role.id;
    if (id == null || id <= 0) return;
    final label = '@${role.mentionLabel}';
    final suffix = text.substring(query.end);
    final inserted =
        '$label${suffix.isEmpty || !RegExp(r'\s').hasMatch(suffix[0]) ? ' ' : ''}';
    value = TextEditingValue(
      text: text.replaceRange(query.start, query.end, inserted),
      selection: TextSelection.collapsed(offset: query.start + inserted.length),
    );
    _roleRanges.add(_RoleRange(query.start, query.start + label.length, id));
    _roleRanges.sort((a, b) => a.start.compareTo(b.start));
    notifyListeners();
  }

  void _expandRoleTokens() {
    final matches = RegExp(r'<@&(\d+)>').allMatches(text).toList().reversed;
    for (final match in matches) {
      final id = int.tryParse(match.group(1)!);
      if (id == null || id <= 0) continue;
      final label = '@${_roleNames[id] ?? 'роль'}';
      final current = value;
      final caret = current.selection.baseOffset;
      value = TextEditingValue(
        text: current.text.replaceRange(match.start, match.end, label),
        selection: TextSelection.collapsed(
          offset: caret < match.start
              ? caret
              : caret <= match.end
              ? match.start + label.length
              : caret + label.length - (match.end - match.start),
        ),
      );
      _roleRanges.add(_RoleRange(match.start, match.start + label.length, id));
      _roleRanges.sort((a, b) => a.start.compareTo(b.start));
    }
  }

  @override
  set text(String source) {
    final parsed = MessageFormatting.parse(source);
    _ranges = List.of(parsed.ranges);
    _roleRanges.clear();
    super.value = TextEditingValue(
      text: parsed.text,
      selection: const TextSelection.collapsed(offset: -1),
    );
    _expandRoleTokens();
  }

  @override
  set value(TextEditingValue next) {
    final old = super.value.text;
    if (old != next.text) {
      var start = 0;
      while (start < old.length &&
          start < next.text.length &&
          old[start] == next.text[start]) {
        start++;
      }
      var suffix = 0;
      while (suffix < old.length - start &&
          suffix < next.text.length - start &&
          old[old.length - suffix - 1] ==
              next.text[next.text.length - suffix - 1]) {
        suffix++;
      }
      final oldEnd = old.length - suffix;
      final delta = next.text.length - old.length;
      final updatedRoles = <_RoleRange>[];
      for (final role in _roleRanges) {
        if (oldEnd <= role.start) {
          updatedRoles.add(
            _RoleRange(role.start + delta, role.end + delta, role.id),
          );
        } else if (start >= role.end) {
          updatedRoles.add(role);
        } // Editing inside a mention turns it into ordinary text.
      }
      _roleRanges
        ..clear()
        ..addAll(updatedRoles);
      int shift(int position, bool end) {
        if (position < start || (position == start && !end)) return position;
        if (position >= oldEnd) return position + delta;
        return end ? next.text.length - suffix : start;
      }

      _ranges = [
        for (final r in _ranges)
          if (shift(r.end, true) > shift(r.start, false))
            MessageTextRange(
              shift(r.start, false),
              shift(r.end, true),
              r.format,
              r.data,
            ),
      ];
    }
    super.value = next;
  }

  void toggleFormat(
    MessageFormat format, {
    String? data,
    TextSelection? selectedRange,
  }) {
    final selected = selectedRange ?? selection;
    if (!selected.isValid ||
        selected.isCollapsed ||
        selected.end > text.length) {
      return;
    }
    final start = selected.start;
    final end = selected.end;
    final remove = _ranges.any(
      (r) => r.format == format && r.start <= start && r.end >= end,
    );
    final updated = <MessageTextRange>[];
    for (final r in _ranges) {
      if (r.format != format || r.end <= start || r.start >= end) {
        updated.add(r);
        continue;
      }
      if (r.start < start) {
        updated.add(MessageTextRange(r.start, start, r.format, r.data));
      }
      if (r.end > end) {
        updated.add(MessageTextRange(end, r.end, r.format, r.data));
      }
    }
    if (!remove) updated.add(MessageTextRange(start, end, format, data));
    _ranges = updated;
    notifyListeners();
  }

  void insertDate(DateTime date, {TextSelection? selectedRange}) {
    final selected = selectedRange ?? selection;
    final valid = selected.isValid && selected.end <= text.length;
    final start = valid ? selected.start : text.length;
    final end = valid ? selected.end : start;
    String pad(int n) => n.toString().padLeft(2, '0');
    final label =
        '${pad(date.day)}.${pad(date.month)}.${date.year} ${pad(date.hour)}:${pad(date.minute)}';
    value = TextEditingValue(
      text: text.replaceRange(start, end, label),
      selection: TextSelection.collapsed(offset: start + label.length),
    );
    _ranges.add(
      MessageTextRange(
        start,
        start + label.length,
        MessageFormat.date,
        date.toUtc().toIso8601String(),
      ),
    );
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final points = <int>{
      0,
      text.length,
      for (final r in _ranges) ...[r.start, r.end],
    };
    final sorted = points.toList()..sort();
    final spans = <InlineSpan>[];
    for (var i = 0; i < sorted.length - 1; i++) {
      final start = sorted[i];
      final end = sorted[i + 1];
      var current = style ?? const TextStyle();
      for (final r in _ranges.where((r) => r.start <= start && r.end >= end)) {
        current = messageFormatStyle(current, r.format);
      }
      spans.addAll(
        EmojiTextParser.parse(
          text.substring(start, end),
          baseTextStyle: current,
          emojiSize: 18,
        ),
      );
    }
    return TextSpan(style: style, children: spans);
  }
}

TextStyle messageFormatStyle(TextStyle base, MessageFormat format) =>
    switch (format) {
      MessageFormat.bold => base.copyWith(fontWeight: FontWeight.bold),
      MessageFormat.italic => base.copyWith(fontStyle: FontStyle.italic),
      MessageFormat.underline || MessageFormat.link => base.copyWith(
        decoration: TextDecoration.combine([
          if (base.decoration != null) base.decoration!,
          TextDecoration.underline,
        ]),
      ),
      MessageFormat.strike => base.copyWith(
        decoration: TextDecoration.combine([
          if (base.decoration != null) base.decoration!,
          TextDecoration.lineThrough,
        ]),
      ),
      MessageFormat.code => base.copyWith(fontFamily: 'monospace'),
      MessageFormat.quote => base.copyWith(
        fontStyle: FontStyle.italic,
        backgroundColor: const Color(0x22888888),
      ),
      MessageFormat.spoiler => base.copyWith(
        backgroundColor: const Color(0x44888888),
      ),
      MessageFormat.date => base.copyWith(decoration: TextDecoration.underline),
    };

class _RoleRange {
  const _RoleRange(this.start, this.end, this.id);
  final int start;
  final int end;
  final int id;
}
