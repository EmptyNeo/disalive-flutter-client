import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/presentation/features/chat/user_mention.dart';
import 'package:disalive/presentation/widgets/message_editing_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('role name is visible in input while id is sent', () {
    final controller = MessageEditingController();
    addTearDown(controller.dispose);
    controller.text = 'Привет @но';
    const role = RoleMember(id: 42, name: 'Новая роль');
    controller.insertRole(const UserMentionQuery(7, 10, 'но'), role);

    expect(controller.text, 'Привет @Новая роль ');
    expect(controller.formattedText, 'Привет <@&42> ');

    controller.value = TextEditingValue(
      text: '${controller.text}ещё',
      selection: TextSelection.collapsed(offset: controller.text.length + 3),
    );
    expect(controller.formattedText, 'Привет <@&42> ещё');
  });

  test('saved role tokens expand to names and survive nearby edits', () {
    final controller = MessageEditingController();
    addTearDown(controller.dispose);
    controller.setKnownRoles(const [RoleMember(id: 42, name: 'Новая роль')]);
    controller.text = '**Привет <@&42>**!';

    expect(controller.text, 'Привет @Новая роль!');
    expect(controller.formattedText, '**Привет <@&42>**!');

    controller.value = TextEditingValue(
      text: '${controller.text} ещё',
      selection: TextSelection.collapsed(offset: controller.text.length + 4),
    );
    expect(controller.formattedText, '**Привет <@&42>**! ещё');
  });

  test('multiple role names serialize to their own ids', () {
    final controller = MessageEditingController();
    addTearDown(controller.dispose);
    controller.setKnownRoles(const [
      RoleMember(id: 42, name: 'Роль'),
      RoleMember(id: 77, name: 'Роль'),
    ]);
    controller.text = '<@&42> и <@&77>';

    expect(controller.text, '@Роль и @Роль');
    expect(controller.formattedText, '<@&42> и <@&77>');
  });

  test('stored role id stays hidden until role list arrives', () {
    final controller = MessageEditingController();
    addTearDown(controller.dispose);
    controller.text = 'Привет <@&42>';
    expect(controller.text, 'Привет @роль');
    expect(controller.formattedText, 'Привет <@&42>');

    controller.setKnownRoles(const [RoleMember(id: 42, name: 'Модераторы')]);
    expect(controller.text, 'Привет @Модераторы');
    expect(controller.formattedText, 'Привет <@&42>');
  });
}
