import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/domain/services/message_formatting.dart';
import 'package:disalive/presentation/features/chat/role_mention.dart';
import 'package:disalive/presentation/features/chat/user_mention.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('role mentions use a stable id and do not overlap user mentions', () {
    const role = RoleMember(id: 42, name: 'Новая роль');
    const value = TextEditingValue(
      text: 'Привет @нов',
      selection: TextSelection.collapsed(offset: 11),
    );
    final query = UserMention.queryAtCaret(value)!;
    final inserted = RoleMention.insert(value, query, role);

    expect(inserted.text, 'Привет <@&42> ');
    expect(inserted.selection.baseOffset, inserted.text.length);
    expect(RoleMention.findAll(inserted.text).single.roleId, 42);
    expect(UserMention.findAll(inserted.text), isEmpty);
    expect(role.mentionLabel, 'Новая роль');
  });

  test('only complete role tokens with positive ids are recognized', () {
    expect(
      RoleMention.findAll('@&2 <@&0> <@&7> <@&8abc> <@&9').map((m) => m.roleId),
      [7],
    );
  });

  test('message formatting preserves role tokens', () {
    const source = 'Привет **<@&42>**';
    final parsed = MessageFormatting.parse(source);
    expect(parsed.text, 'Привет <@&42>');
    expect(RoleMention.findAll(parsed.text).single.roleId, 42);
    expect(
      MessageFormatting.serializeMarkdown(parsed.text, parsed.ranges),
      source,
    );
  });
}
