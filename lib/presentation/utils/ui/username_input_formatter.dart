import 'package:flutter/services.dart';

/// Удаляет ведущие символы `@` при вводе или вставке имени пользователя,
/// сохраняя корректную позицию курсора.
class LeadingAtUsernameFormatter extends TextInputFormatter {
  const LeadingAtUsernameFormatter();

  static final RegExp _leadingAtRegex = RegExp(r'^@+');

  static String normalize(String value) =>
      value.trim().replaceFirst(_leadingAtRegex, '');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final match = _leadingAtRegex.firstMatch(newValue.text);
    if (match == null) return newValue;

    final removed = match.end;
    final cleaned = newValue.text.substring(removed);

    int shiftOffset(int offset) {
      if (offset < 0) return offset;
      return (offset - removed).clamp(0, cleaned.length);
    }

    return TextEditingValue(
      text: cleaned,
      selection: TextSelection(
        baseOffset: shiftOffset(newValue.selection.baseOffset),
        extentOffset: shiftOffset(newValue.selection.extentOffset),
        affinity: newValue.selection.affinity,
        isDirectional: newValue.selection.isDirectional,
      ),
      composing: TextRange.empty,
    );
  }
}
