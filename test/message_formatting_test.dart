import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/models/message.dart';
import 'package:disalive/domain/services/message_formatting.dart';
import 'package:disalive/presentation/features/chat/widgets/message_formatting_menu.dart';
import 'package:disalive/presentation/features/message/widgets/message_link_text.dart';
import 'package:disalive/presentation/utils/fcm/format_message.dart';
import 'package:disalive/presentation/widgets/message_editing_controller.dart';
import 'package:disalive/presentation/widgets/action_bottom_sheet.dart';
import 'package:disalive/presentation/widgets/app_date_time_picker_sheet.dart';
import 'package:disalive/presentation/widgets/app_text_input_sheet.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the exact message returned by the server', () {
    const source =
        '**1** *2* __3__ ~~4~~ > 5 `6` ||7|| '
        '[8](https://disalive.ru/) <t:1795661820:f>';
    final parsed = MessageFormatting.parse(source);
    expect(
      parsed.ranges.map((r) => r.format).toSet(),
      MessageFormat.values.toSet(),
    );
    expect(
      parsed.ranges.firstWhere((r) => r.format == MessageFormat.link).data,
      'https://disalive.ru/',
    );
    expect(parsed.text, isNot(contains('**')));
    expect(parsed.text, isNot(contains('<t:')));
    expect(parsed.text, contains('1 2 3 4 5 6 7 8'));
    expect(parsed.text, contains('26.11.2026'));
    final encoded = MessageFormatting.serializeMarkdown(
      parsed.text,
      parsed.ranges,
    );
    expect(encoded, contains('> 5 `6`'));
    expect(MessageFormatting.parse(encoded).text, parsed.text);
  });

  test('serializes mobile styles in the server text format', () {
    final text = 'Bold Italic Underline Strike Code Secret Site date';
    final ranges = [
      const MessageTextRange(0, 4, MessageFormat.bold),
      const MessageTextRange(5, 11, MessageFormat.italic),
      const MessageTextRange(12, 21, MessageFormat.underline),
      const MessageTextRange(22, 28, MessageFormat.strike),
      const MessageTextRange(29, 33, MessageFormat.code),
      const MessageTextRange(34, 40, MessageFormat.spoiler),
      const MessageTextRange(41, 45, MessageFormat.link, 'https://example.com'),
      const MessageTextRange(
        46,
        50,
        MessageFormat.date,
        '2026-11-26T10:00:00Z',
      ),
    ];
    final encoded = MessageFormatting.serializeMarkdown(text, ranges);
    expect(encoded, contains('**Bold**'));
    expect(encoded, contains('*Italic*'));
    expect(encoded, contains('__Underline__'));
    expect(encoded, contains('~~Strike~~'));
    expect(encoded, contains('`Code`'));
    expect(encoded, contains('||Secret||'));
    expect(encoded, contains('[Site](https://example.com)'));
    expect(encoded, contains('<t:1795687200:f>'));
    expect(MessageFormatting.parse(encoded).text, contains('Bold Italic'));
  });

  test('Markdown markers render without showing stars or other delimiters', () {
    const source =
        '**Bold** *Italic* __Underline__ ~~Strike~~ `Code` '
        '||Secret|| [Site](https://example.com)\n> Quote';
    final parsed = MessageFormatting.parse(source);
    expect(parsed.text, 'Bold Italic Underline Strike Code Secret Site\nQuote');
    expect(parsed.ranges.map((r) => r.format).toSet(), {
      MessageFormat.bold,
      MessageFormat.italic,
      MessageFormat.underline,
      MessageFormat.strike,
      MessageFormat.code,
      MessageFormat.spoiler,
      MessageFormat.link,
      MessageFormat.quote,
    });
    expect(
      MessageFormatting.plainText(source, hideSpoilers: true),
      'Bold Italic Underline Strike Code [Скрытый текст] Site\nQuote',
    );
    expect(MessageFormatting.parse('**literal').text, '**literal');
    expect(MessageFormatting.parse(':news_40:').text, ':news_40:');
  });

  test('editing keeps styles during insertion and partial removal', () {
    final controller = MessageEditingController()..text = '**Hello** world';
    addTearDown(controller.dispose);
    expect(controller.text, 'Hello world');
    controller.value = const TextEditingValue(
      text: 'Hello! world',
      selection: TextSelection.collapsed(offset: 6),
    );
    expect(controller.formattedText, '**Hello!** world');
    controller.selection = const TextSelection(baseOffset: 1, extentOffset: 4);
    controller.toggleFormat(MessageFormat.bold);
    expect(controller.formattedText, '**H**ell**o!** world');
    controller.clear();
    expect(controller.ranges, isEmpty);
    expect(controller.formattedText, isEmpty);
  });

  test('chat preview and notification keep spoilers hidden', () {
    const source = '**Hello** ||secret||';
    const chat = Chat(id: 1, name: 'Chat', lastMessageText: source);
    expect(chat.lastMessagePreview, 'Hello [Скрытый текст]');
    expect(chat.toMap()['lastMessageText'], source);
    const message = Message(text: source);
    expect(FormatMessage.getBody(message), 'Hello [Скрытый текст]');
    expect(message.plainText, 'Hello secret');
  });

  testWidgets(
    'mobile selection toolbar shows formatting before system actions',
    (tester) async {
      final controller = MessageEditingController()..text = 'Hello world';
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: Center(
              child: CupertinoTextField(
                controller: controller,
                contextMenuBuilder: (context, state) =>
                    MessageFormattingMenu.toolbar(context, state, controller),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CupertinoTextField));
      await tester.pump();
      controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );
      await tester.pump();
      final state = tester.state<EditableTextState>(find.byType(EditableText));
      expect(state.showToolbar(), isTrue);
      await tester.pump();
      final toolbar = tester.widget<CupertinoAdaptiveTextSelectionToolbar>(
        find.byType(CupertinoAdaptiveTextSelectionToolbar),
      );
      expect(toolbar.buttonItems!.first.label, 'Форматирование');
      expect(find.text('Форматирование'), findsOneWidget);
    },
  );

  testWidgets('formatting choices use the app action sheet', (tester) async {
    final controller = MessageEditingController()..text = 'Hello';
    addTearDown(controller.dispose);
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => MessageFormattingMenu.show(context, controller),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(ActionBottomSheet), findsOneWidget);
    await tester.tap(find.text('Жирный'));
    await tester.pumpAndSettle();
    expect(controller.formattedText, '**Hello**');
  });

  testWidgets('selection toolbar applies bold to the selected editor text', (
    tester,
  ) async {
    final controller = MessageEditingController()..text = 'Hello world';
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: Center(
            child: CupertinoTextField(
              controller: controller,
              contextMenuBuilder: (context, state) =>
                  MessageFormattingMenu.toolbar(context, state, controller),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(CupertinoTextField));
    await tester.pump();
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await tester.pump();
    final editor = tester.state<EditableTextState>(find.byType(EditableText));
    expect(editor.showToolbar(), isTrue);
    await tester.pump();
    await tester.tap(find.text('Форматирование'));
    await tester.pumpAndSettle();
    expect(find.byType(ActionBottomSheet), findsOneWidget);
    await tester.tap(find.text('Жирный'));
    await tester.pumpAndSettle();
    expect(controller.formattedText, '**Hello** world');
    final rendered = editor.renderEditable.text as TextSpan;
    expect(
      rendered.children!.whereType<TextSpan>().any(
        (span) =>
            span.text == 'Hello' && span.style?.fontWeight == FontWeight.bold,
      ),
      isTrue,
    );
  });

  testWidgets('link input uses app sheet and validates URL', (tester) async {
    final controller = MessageEditingController()..text = 'Site';
    addTearDown(controller.dispose);
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => MessageFormattingMenu.apply(
                context,
                controller,
                MessageFormat.link,
              ),
              child: const Text('Open link'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open link'));
    await tester.pumpAndSettle();
    expect(find.byType(AppTextInputSheet), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('app_text_input_sheet_field')),
      'invalid',
    );
    expect(
      tester
          .widget<CupertinoTextField>(
            find.byKey(const ValueKey('app_text_input_sheet_field')),
          )
          .controller!
          .text,
      'invalid',
    );
    expect(
      tester
          .widget<AppTextInputSheet>(find.byType(AppTextInputSheet))
          .validator!('invalid'),
      'Введите ссылку http или https',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('app_text_input_sheet_save')));
    await tester.pumpAndSettle();
    expect(find.byType(AppTextInputSheet), findsOneWidget);
    expect(find.text('Введите ссылку http или https'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('app_text_input_sheet_field')),
      'https://disalive.ru/',
    );
    await tester.tap(find.byKey(const ValueKey('app_text_input_sheet_save')));
    await tester.pumpAndSettle();
    expect(controller.formattedText, '[Site](https://disalive.ru/)');
  });

  testWidgets('date picker uses app calendar and inserts date', (tester) async {
    final controller = MessageEditingController()..text = 'Date';
    addTearDown(controller.dispose);
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => MessageFormattingMenu.apply(
                context,
                controller,
                MessageFormat.date,
              ),
              child: const Text('Open date'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open date'));
    await tester.pumpAndSettle();
    expect(find.byType(AppDateTimePickerSheet), findsOneWidget);
    expect(find.byType(CupertinoDatePicker), findsNothing);
    await tester.tap(find.byKey(const ValueKey('date_day_15')));
    await tester.pump();
    await tester.drag(
      find.descendant(
        of: find.byType(AppDateTimePickerSheet),
        matching: find.byType(SingleChildScrollView),
      ),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('app_date_time_picker_save')));
    await tester.pumpAndSettle();
    expect(controller.ranges.single.format, MessageFormat.date);
    expect(controller.formattedText, matches(RegExp(r'^<t:\d+:f>$')));
  });

  testWidgets('tapping a message date opens the app modal', (tester) async {
    await tester.pumpWidget(
      const CupertinoApp(
        home: CupertinoPageScaffold(
          child: MessageLinkText(
            text: '<t:1795661820:f>',
            style: TextStyle(fontSize: 16),
          ),
        ),
      ),
    );
    await tester.tap(find.textContaining('26.11.2026', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.text('Дата'), findsOneWidget);
    expect(find.text('Закрыть'), findsOneWidget);
    expect(find.byType(CupertinoAlertDialog), findsNothing);
  });

  testWidgets('spoiler hides content until tapped; preview never reveals it', (
    tester,
  ) async {
    const source = '||secret||';
    await tester.pumpWidget(
      const CupertinoApp(
        home: CupertinoPageScaffold(
          child: MessageLinkText(text: source, style: TextStyle(fontSize: 16)),
        ),
      ),
    );
    expect(find.text('secret', findRichText: true), findsNothing);
    await tester.tap(find.text('••••••'));
    await tester.pump();
    expect(find.text('secret', findRichText: true), findsOneWidget);
    await tester.pumpWidget(
      const CupertinoApp(
        home: CupertinoPageScaffold(
          child: MessageLinkText(
            text: source,
            style: TextStyle(fontSize: 16),
            preview: true,
          ),
        ),
      ),
    );
    expect(find.text('secret', findRichText: true), findsNothing);
    expect(find.text('[Скрытый текст]', findRichText: true), findsOneWidget);
  });
}
