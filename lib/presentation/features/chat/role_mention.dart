import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/presentation/features/chat/user_mention.dart';
import 'package:flutter/services.dart';

/// Stable role mention code stored in message text, independent of role renames.
class RoleMention {
  const RoleMention(this.start, this.end, this.roleId);

  final int start;
  final int end;
  final int roleId;

  static final RegExp _pattern = RegExp(r'<@&(\d+)>');
  static final RegExp _everyoneTextPattern = RegExp(
    r'(?<![\p{L}\p{N}_@])@everyone(?![\p{L}\p{N}_])',
    unicode: true,
    caseSensitive: false,
  );

  static Iterable<RoleMention> findAll(String text) sync* {
    for (final match in _pattern.allMatches(text)) {
      final id = int.tryParse(match.group(1)!);
      if (id != null && id > 0) yield RoleMention(match.start, match.end, id);
    }
  }

  static Iterable<({int start, int end})> findEveryoneTextAll(
    String text,
  ) sync* {
    for (final match in _everyoneTextPattern.allMatches(text)) {
      yield (start: match.start, end: match.end);
    }
  }

  static TextEditingValue insert(
    TextEditingValue value,
    UserMentionQuery query,
    RoleMember role,
  ) {
    final token = role.mentionToken;
    if (token == null) return value;
    final suffix = value.text.substring(query.end);
    final mention =
        '$token${suffix.isEmpty || !RegExp(r'\s').hasMatch(suffix[0]) ? ' ' : ''}';
    return TextEditingValue(
      text: value.text.replaceRange(query.start, query.end, mention),
      selection: TextSelection.collapsed(offset: query.start + mention.length),
    );
  }
}
