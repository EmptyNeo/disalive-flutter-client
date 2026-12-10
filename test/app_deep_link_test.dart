import 'package:disalive/domain/my_router.dart';
import 'package:disalive/domain/services/app_deep_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppDeepLink custom scheme (disalive://)', () {
    test('normalizes disalive:// URIs to web-compatible routes', () {
      expect(
        AppDeepLink.routeFromUri(Uri.parse('disalive://profiles/neo')),
        '/profiles/neo',
      );
      expect(
        AppDeepLink.routeFromUri(Uri.parse('disalive://invite/my-server')),
        '/invite/my-server',
      );
      expect(
        AppDeepLink.routeFromUri(
          Uri.parse('disalive://bot/tee7?start=ref_123'),
        ),
        '/bot/tee7?start=ref_123',
      );
      expect(
        AppDeepLink.routeFromUri(Uri.parse('disalive://addstickers/42')),
        '/addstickers/42',
      );
    });

    test('parses all four disalive:// deep link targets', () {
      expect(
        AppDeepLink.parseUri(Uri.parse('disalive://profiles/neo')),
        const ProfileDeepLinkTarget('neo'),
      );
      expect(
        AppDeepLink.parseUri(Uri.parse('disalive://invite/Ab12Cd34')),
        const InviteDeepLinkTarget('Ab12Cd34'),
      );
      expect(
        AppDeepLink.parseUri(Uri.parse('disalive://bot/tee7')),
        const BotDeepLinkTarget('tee7'),
      );
      expect(
        AppDeepLink.parseUri(Uri.parse('disalive://bot/tee7?start=promo_42')),
        const BotDeepLinkTarget('tee7', startPayload: 'promo_42'),
      );
      expect(
        AppDeepLink.parseUri(Uri.parse('disalive://addstickers/42')),
        const StickerPackDeepLinkTarget(42),
      );
    });
  });

  group('AppDeepLink web hash routes (/#/...)', () {
    test('parses Flutter Web hash URLs for all four routes', () {
      expect(
        AppDeepLink.parseUri(
          Uri.parse('https://disalive.ru/app/#/profiles/neo'),
        ),
        const ProfileDeepLinkTarget('neo'),
      );
      expect(
        AppDeepLink.parseUri(
          Uri.parse('https://disalive.ru/app/#/invite/my-server'),
        ),
        const InviteDeepLinkTarget('my-server'),
      );
      expect(
        AppDeepLink.parseUri(
          Uri.parse('https://disalive.ru/app/#/bot/tee7'),
        ),
        const BotDeepLinkTarget('tee7'),
      );
      expect(
        AppDeepLink.parseUri(
          Uri.parse('https://disalive.ru/app/#/bot/tee7?start=abc-123'),
        ),
        const BotDeepLinkTarget('tee7', startPayload: 'abc-123'),
      );
      expect(
        AppDeepLink.parseUri(
          Uri.parse('https://disalive.ru/app/#/addstickers/99'),
        ),
        const StickerPackDeepLinkTarget(99),
      );
    });

    test('parses routes built by MyRouter helpers', () {
      expect(
        AppDeepLink.parseRoute(MyRouter.profileRoute('alex.smith')),
        const ProfileDeepLinkTarget('alex.smith'),
      );
      expect(
        AppDeepLink.parseRoute(MyRouter.inviteRoute('my-server')),
        const InviteDeepLinkTarget('my-server'),
      );
      expect(
        AppDeepLink.parseRoute(
          MyRouter.botRoute('tee7', startPayload: 'hello_1'),
        ),
        const BotDeepLinkTarget('tee7', startPayload: 'hello_1'),
      );
      expect(
        AppDeepLink.parseRoute(MyRouter.addStickersRoute(7)),
        const StickerPackDeepLinkTarget(7),
      );
    });

    test('rejects invalid routes, non-numeric packId and invalid start payload', () {
      expect(AppDeepLink.parseRoute('/'), isNull);
      expect(AppDeepLink.parseRoute('/profiles/'), isNull);
      expect(AppDeepLink.parseRoute('/invite/a/b'), isNull);
      expect(AppDeepLink.parseRoute('/addstickers/abc'), isNull);
      expect(AppDeepLink.parseRoute('/addstickers/0'), isNull);
      expect(AppDeepLink.parseRoute('/unknown/123'), isNull);

      // Invalid start payload is stripped while still opening the bot chat
      expect(
        AppDeepLink.parseRoute('/bot/tee7?start=bad%20space!'),
        const BotDeepLinkTarget('tee7', startPayload: null),
      );
    });
  });
}
