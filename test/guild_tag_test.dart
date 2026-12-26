import 'dart:convert';

import 'package:disalive/data/repositories/guild_tag_repository_impl.dart';
import 'package:disalive/domain/enums/guild_tag_badge.dart';
import 'package:disalive/domain/models/guild_tag.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/presentation/features/guild_tag/guild_tag_server_card_sheet.dart';
import 'package:disalive/presentation/widgets/guild_tag_chip.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeSecureStorage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'test_session_key';
}

void main() {
  group('GuildTagBadge, GuildTag, GuildTagServerCard & UserModel', () {
    test('GuildTagBadge has 16 badges and safe fallback to shield', () {
      expect(GuildTagBadge.values.length, 16);
      expect(GuildTagBadge.fromString('code'), GuildTagBadge.code);
      expect(GuildTagBadge.fromString('  CROWN '), GuildTagBadge.crown);
      expect(GuildTagBadge.fromString('unknown_badge'), GuildTagBadge.shield);
      expect(GuildTagBadge.fromString(null), GuildTagBadge.shield);
      expect(GuildTagBadge.code.resourcePath, '/resources/guild-tags/code.svg');
      expect(
        GuildTagBadge.code.imageUrl,
        'https://disalive.ru/resources/guild-tags/code.svg',
      );
    });

    test('parses GuildTag, GuildTagServerCard and UserModel.serverTag', () {
      final tag = GuildTag.fromMap({
        'serverId': '12',
        'serverName': 'Disalive',
        'pathAvatar': '/uploads/servers/12.png',
        'tag': 'DSLV',
        'badge': 'code',
        'color': '#0e6ee2',
      });
      expect(tag.serverId, 12);
      expect(tag.tag, 'DSLV');
      expect(tag.badgeEnum, GuildTagBadge.code);
      expect(tag.toMap()['serverId'], 12);
      expect(tag.copyWith(tag: 'DEV').tag, 'DEV');

      final user = UserModel.fromMap({
        'id': 42,
        'username': 'neo',
        'displayName': 'EmptyNeo',
        'serverTag': tag.toMap(),
      });
      expect(user.serverTag, tag);
      expect(user.toMap()['serverTag'], tag.toMap());
      expect(user.copyWith(clearServerTag: true).serverTag, isNull);

      final card = GuildTagServerCard.fromMap({
        'id': 12,
        'name': 'Disalive',
        'description': 'Официальный сервер\nhttps://disalive.ru',
        'pathAvatar': '/uploads/servers/12.png',
        'pathBanner': '/uploads/servers/12_banner.png',
        'tags': ['gamedev', 'community'],
        'isPrivate': '0',
        'memberCount': '25',
        'onlineMemberCount': 3,
        'isMember': 1,
        'isEquipped': false,
        'serverTag': tag.toMap(),
      });
      expect(card.id, 12);
      expect(card.tags, ['gamedev', 'community']);
      expect(card.isPrivate, isFalse);
      expect(card.memberCount, 25);
      expect(card.onlineMemberCount, 3);
      expect(card.isMember, isTrue);
      expect(card.isEquipped, isFalse);
      expect(card.serverTag, tag);

      expect(GuildTagServerCardSheet.pluralMembers(1), '1 участник');
      expect(GuildTagServerCardSheet.pluralMembers(2), '2 участника');
      expect(GuildTagServerCardSheet.pluralMembers(5), '5 участников');
      expect(GuildTagServerCardSheet.pluralMembers(11), '11 участников');
      expect(GuildTagServerCardSheet.pluralMembers(21), '21 участник');
    });
  });

  group('GuildTagRepositoryImpl', () {
    test(
      'calls servers/guildTag.php (get/card/save) and users/guildTag.php (get/equip with 0) and syncs cache',
      () async {
        final recordedRequests = <Map<String, String>>[];
        var failNextEquip = false;

        final mockClient = MockClient((request) async {
          final body = Map<String, String>.from(request.bodyFields);
          recordedRequests.add({
            'path': request.url.path,
            ...body,
          });

          if (request.url.path.endsWith('servers/guildTag.php')) {
            switch (body['action']) {
              case 'get':
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {
                      'serverTag': {
                        'serverId': 12,
                        'serverName': 'Disalive',
                        'tag': 'DSLV',
                        'badge': 'code',
                        'color': '#0e6ee2',
                      },
                      'badges': ['shield', 'code', 'crown'],
                    },
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              case 'card':
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {
                      'card': {
                        'id': 12,
                        'name': 'Disalive',
                        'memberCount': 25,
                        'onlineMemberCount': 3,
                        'isMember': true,
                        'isEquipped': false,
                        'serverTag': {
                          'serverId': 12,
                          'serverName': 'Disalive',
                          'tag': 'DSLV',
                          'badge': 'code',
                          'color': '#0e6ee2',
                        },
                      },
                    },
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              case 'save':
                final tagStr = body['tag'] ?? '';
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {
                      'serverTag': tagStr.isEmpty
                          ? null
                          : {
                              'serverId': 12,
                              'serverName': 'Disalive',
                              'tag': tagStr,
                              'badge': body['badge'],
                              'color': body['color'],
                            },
                    },
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
            }
          }

          if (request.url.path.endsWith('users/guildTag.php')) {
            switch (body['action']) {
              case 'get':
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {
                      'activeTag': {
                        'serverId': 12,
                        'serverName': 'Disalive',
                        'tag': 'DSLV',
                        'badge': 'code',
                        'color': '#0e6ee2',
                      },
                      'activeServerId': 12,
                      'availableTags': [
                        {
                          'serverId': 12,
                          'serverName': 'Disalive',
                          'tag': 'DSLV',
                          'badge': 'code',
                          'color': '#0e6ee2',
                        },
                      ],
                    },
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              case 'equip':
                if (failNextEquip) {
                  return http.Response(
                    jsonEncode({'success': false, 'error': 'Ошибка сервера'}),
                    500,
                    headers: {'content-type': 'application/json; charset=utf-8'},
                  );
                }
                final serverId = int.tryParse(body['serverId'] ?? '0') ?? 0;
                return http.Response(
                  jsonEncode({
                    'success': true,
                    'data': {
                      'activeTag': serverId == 0
                          ? null
                          : {
                              'serverId': serverId,
                              'serverName': 'Disalive',
                              'tag': 'DSLV',
                              'badge': 'code',
                              'color': '#0e6ee2',
                            },
                      'activeServerId': serverId == 0 ? null : serverId,
                    },
                  }),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
            }
          }

          return http.Response('Not found', 404);
        });

        final repo = GuildTagRepositoryImpl(
          HttpClientService(
            client: mockClient,
            secureStorage: _FakeSecureStorage(),
          ),
        );

        // 1. servers/guildTag.php action=get
        final serverTagRes = await repo.getServerTag(12);
        expect(serverTagRes.isRight(), isTrue);
        serverTagRes.fold((_) => fail('expected right'), (data) {
          expect(data.serverTag?.tag, 'DSLV');
          expect(data.badges, ['shield', 'code', 'crown']);
        });

        // 2. servers/guildTag.php action=card
        final cardRes = await repo.getServerCard(12);
        expect(cardRes.isRight(), isTrue);
        cardRes.fold((_) => fail('expected right'), (card) {
          expect(card.id, 12);
          expect(card.memberCount, 25);
        });

        // 3. users/guildTag.php action=get caches result
        final userTagsRes = await repo.getUserTags();
        expect(userTagsRes.isRight(), isTrue);
        expect(repo.getCachedUserTags()?.activeServerId, 12);

        // 4. users/guildTag.php action=equip with null sends serverId: '0' and clears activeTag in cache
        final unequipRes = await repo.equipUserTag(null);
        expect(unequipRes.isRight(), isTrue);
        expect(recordedRequests.last['action'], 'equip');
        expect(recordedRequests.last['serverId'], '0');
        expect(repo.getCachedUserTags()?.activeTag, isNull);
        expect(repo.getCachedUserTags()?.activeServerId, isNull);

        // 5. equip back serverId=12
        final equipRes = await repo.equipUserTag(12);
        expect(equipRes.isRight(), isTrue);
        expect(recordedRequests.last['serverId'], '12');
        expect(repo.getCachedUserTags()?.activeServerId, 12);

        // Failed equip preserves cache
        failNextEquip = true;
        final failRes = await repo.equipUserTag(null);
        expect(failRes.isLeft(), isTrue);
        expect(repo.getCachedUserTags()?.activeServerId, 12);
        failNextEquip = false;

        // 6. servers/guildTag.php action=save updates and then deletes tag in cache
        final saveRes = await repo.saveServerTag(
          serverId: 12,
          tag: 'NEW',
          badge: GuildTagBadge.flame,
          color: '#ed4245',
        );
        expect(saveRes.isRight(), isTrue);
        expect(repo.getCachedUserTags()?.activeTag?.tag, 'NEW');

        final deleteRes = await repo.saveServerTag(
          serverId: 12,
          tag: '',
          badge: GuildTagBadge.flame,
          color: '#ed4245',
        );
        expect(deleteRes.isRight(), isTrue);
        expect(repo.getCachedUserTags()?.activeTag, isNull);
        expect(repo.getCachedUserTags()?.availableTags, isEmpty);
      },
    );
  });

  group('GuildTagChip widget', () {
    testWidgets('renders uppercase tag and respects interactive flag', (
      tester,
    ) async {
      var tapped = 0;
      const tag = GuildTag(
        serverId: 12,
        serverName: 'Disalive',
        tag: 'dslv',
        badge: 'code',
        color: '#0e6ee2',
      );

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: Column(
              children: [
                GuildTagChip(
                  tag: tag,
                  interactive: true,
                  onTap: () => tapped++,
                ),
                GuildTagChip(
                  tag: tag.copyWith(tag: 'RO'),
                  interactive: false,
                  onTap: () => tapped++,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('DSLV'), findsOneWidget);
      expect(find.text('RO'), findsOneWidget);

      await tester.tap(find.text('DSLV'));
      expect(tapped, 1);

      await tester.tap(find.text('RO'));
      expect(tapped, 1);
    });
  });
}
