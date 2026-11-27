import 'package:disalive/domain/enums/chat_type.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/presentation/features/chat/widgets/chat_header.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chat = Chat(id: 7, name: 'Общий чат', type: ChatType.channel);

  testWidgets('chat header shows who is typing and clears the subtitle', (
    tester,
  ) async {
    Future<void> show(List<String> names) => tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: ChatHeader(
            chat: chat,
            isReconnect: false,
            typingNames: names,
          ),
        ),
      ),
    );

    await show(const ['Аня']);
    expect(find.text('Аня печатает...'), findsOneWidget);

    await show(const ['Аня', 'Борис']);
    expect(find.text('Аня, Борис печатают...'), findsOneWidget);

    await show(const []);
    expect(find.textContaining('печатает'), findsNothing);
    expect(find.textContaining('печатают'), findsNothing);
  });
}
