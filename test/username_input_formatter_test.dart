import 'package:disalive/presentation/utils/ui/username_input_formatter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const formatter = LeadingAtUsernameFormatter();

  test('strips single or multiple leading @ and keeps cursor position', () {
    // Typing "@" at the start
    final typedAt = formatter.formatEditUpdate(
      const TextEditingValue(
        text: 'neo',
        selection: TextSelection.collapsed(offset: 0),
      ),
      const TextEditingValue(
        text: '@neo',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    expect(typedAt.text, 'neo');
    expect(typedAt.selection, const TextSelection.collapsed(offset: 0));

    // Pasting "@@@neo_123"
    final pasted = formatter.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(
        text: '@@@neo_123',
        selection: TextSelection.collapsed(offset: 10),
      ),
    );
    expect(pasted.text, 'neo_123');
    expect(pasted.selection, const TextSelection.collapsed(offset: 7));

    // Unchanged when there is no leading @
    const normal = TextEditingValue(
      text: 'neo_123',
      selection: TextSelection.collapsed(offset: 3),
    );
    expect(formatter.formatEditUpdate(TextEditingValue.empty, normal), normal);
  });

  test('normalize trims whitespace and removes leading @ symbols', () {
    expect(LeadingAtUsernameFormatter.normalize('  @neo  '), 'neo');
    expect(LeadingAtUsernameFormatter.normalize('@@@user_1'), 'user_1');
    expect(LeadingAtUsernameFormatter.normalize('  plain  '), 'plain');
  });
}
