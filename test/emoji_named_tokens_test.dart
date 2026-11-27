import 'package:disalive/domain/models/emojis/emoji_sheet_data.dart';
import 'package:disalive/domain/models/server_emoji_pack.dart';
import 'package:disalive/domain/services/emojis_handler.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/widgets/emoji_text_editing_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final handler = EmojisHandler.instance;
  final builtIn = EmojiSheetData.fromJson('people', {
    'frames': {
      '2': {
        'x': 0,
        'y': 0,
        'name': 'smile',
        'tags': ['радость', 'улыбка'],
      },
    },
  });
  final custom = EmojiSheetData.fromJson('server_au', {
    'frames': {
      '8': {'x': 0, 'y': 0, 'name': 'smile', 'tags': []},
    },
  });
  final news = EmojiSheetData.fromJson('news', {
    'emojis': {
      '40': {
        'name': 'news_40',
        'frames': [
          {'x': 0, 'y': 0},
        ],
      },
    },
  });
  final hyphenated = EmojiSheetData.fromJson('activity', {
    'frames': {
      '55': {'x': 0, 'y': 0, 'name': 'yo-yo'},
    },
  });

  setUp(() {
    handler.sheets['people'] = builtIn;
    handler.sheets['news'] = news;
    handler.sheets['activity'] = hyphenated;
    handler.updateServerEmojiPacksForServer(1, [
      ServerEmojiPack(1, 1, 'My pack', 'server_au', true, [custom]),
    ]);
  });

  tearDown(() {
    handler.sheets.remove('people');
    handler.sheets.remove('news');
    handler.sheets.remove('activity');
    handler.updateServerEmojiPacksForServer(1, []);
  });

  test('named and legacy tokens resolve without colliding', () {
    expect(builtIn.assetPath, 'sprite_sheet_people.png');
    expect(handler.getEmojiByName(':smile:')?.categoryName, 'people');
    expect(handler.getEmojiByName('[people:2]')?.name, 'smile');
    expect(
      handler.getEmojiByName(':server_au/smile:')?.categoryName,
      'server_au',
    );
    expect(handler.getEmojiByName(':unknown:'), isNull);
    expect(handler.getEmojiByName(':smile:')?.token, ':smile:');
    expect(
      handler.getEmojiByName(':server_au/smile:')?.token,
      ':server_au/smile:',
    );
  });

  test('role emoji codes and names with hyphens resolve', () {
    expect(handler.getEmojiByName('news:40')?.token, ':news_40:');
    expect(handler.getEmojiByName('[news:40]')?.token, ':news_40:');
    expect(handler.getEmojiByName(':news_40:')?.id, '40');
    expect(hyphenated.emojis['55']?.token, ':yo-yo:');
    expect(handler.getEmojiByName(':yo-yo:')?.id, '55');
    expect(
      EmojiTextParser.parse(':yo-yo:').whereType<WidgetSpan>(),
      hasLength(1),
    );
  });

  test('animated sheet dimensions are derived from its grid', () {
    final sheet = EmojiSheetData.fromJson('pepe', {
      'meta': {
        'path': 'sprite_sheet_pepe.png',
        'frameSize': {'w': 66, 'h': 66},
        'columns': 24,
        'rows': 23,
      },
      'emojis': {
        '0': {
          'name': 'pepejam2',
          'frames': [
            {'x': 0, 'y': 0},
            {'x': 198, 'y': 0},
          ],
        },
      },
    });

    expect(sheet.sheetWidth, 1584);
    expect(sheet.sheetHeight, 1518);
    expect(sheet.assetPath, 'sprite_sheet_pepe.png');
    expect(sheet.emojis['0']!.sheetWidth, 1584);
  });

  test('search includes tags and names without server prefix', () {
    expect(handler.search('радость').first.name, 'smile');
    expect(handler.search(':smile').length, 2);
  });

  test('text parser and atomic deletion support named tokens', () {
    final spans = EmojiTextParser.parse('Hi :smile: :server_au/smile:');
    expect(spans.whereType<WidgetSpan>().length, 2);

    const formatter = EmojiAtomicDeletionFormatter();
    const old = TextEditingValue(
      text: ':smile: ',
      selection: TextSelection.collapsed(offset: 8),
    );
    final next = formatter.deleteBackward(old);
    expect(next.text, isEmpty);
  });
}
