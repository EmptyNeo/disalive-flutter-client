import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:disalive/app/di/di.dart';
import 'package:disalive/data/repositories/avatar_decoration_repository_impl.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/repositories/avatar_decoration_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/presentation/widgets/animated_svg_decoration.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeStorage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'test-session';
}

class _SvgHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeSvgHttpClient();
}

class _FakeSvgHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeSvgRequest();

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeSvgRequest();

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSvgRequest implements HttpClientRequest {
  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = false;

  @override
  int contentLength = -1;

  @override
  Future<void> addStream(Stream<List<int>> stream) async {}

  @override
  Future<HttpClientResponse> close() async => _FakeSvgResponse();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSvgResponse extends Stream<List<int>> implements HttpClientResponse {
  static final List<int> _bytes = utf8.encode(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"></svg>',
  );

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => 'OK';

  @override
  int get statusCode => 200;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  tearDown(() async {
    AnimatedSvgDecoration.clearCache();
    if (sl.isRegistered<AvatarDecorationRepository>()) {
      sl.unregister<AvatarDecorationRepository>();
    }
  });

  group('AvatarDecorationRepositoryImpl & UserModel cache lookup', () {
    test('fetches, caches decorations, and resolves UserModel by fkAvatarDecoration', () async {
      var hits = 0;
      final client = MockClient((request) async {
        hits++;
        expect(
          request.url.path.endsWith('avatarDecorations/get.php'),
          isTrue,
        );
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'decorations': [
                {
                  'id': 5,
                  'name': 'Злость',
                  'pathImage': '/resources/decorations/angry.svg',
                  'category': 'general',
                  'isFree': true,
                  'sortOrder': 1,
                },
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final repo = AvatarDecorationRepositoryImpl(
        HttpClientService(client: client, secureStorage: _FakeStorage()),
      );
      sl.registerSingleton<AvatarDecorationRepository>(repo);

      final first = await repo.getAvailable();
      final second = await repo.getAvailable();
      expect(hits, 1);
      expect(first.isRight(), isTrue);
      expect(second.isRight(), isTrue);
      expect(repo.getByIdCached(5)?.name, 'Злость');
      expect(
        repo.getByIdCached(5)?.imageUrl,
        'https://disalive.ru/resources/decorations/angry.svg',
      );

      // User payload containing only fkAvatarDecoration resolves from cache
      final user = UserModel.fromMap({
        'id': 1,
        'username': 'neo',
        'fkAvatarDecoration': 5,
      });
      expect(user.resolvedAvatarDecoration?.name, 'Злость');
      expect(
        user.avatarDecorationUrl,
        'https://disalive.ru/resources/decorations/angry.svg',
      );

      // Clearing decoration serializes fkAvatarDecoration: 0
      final cleared = user.copyWith(
        clearAvatarDecoration: true,
        changeAvatarDecoration: true,
      );
      expect(cleared.toMap()['fkAvatarDecoration'], 0);
    });
  });

  group('BuildAvatar decoration rendering', () {
    testWidgets('renders SVG overlay only for user avatars, not groups', (
      tester,
    ) async {
      const deco = AvatarDecoration(
        id: 5,
        name: 'Злость',
        pathImage: '/resources/decorations/angry.svg',
      );

      await HttpOverrides.runZoned(() async {
        await tester.pumpWidget(
          CupertinoApp(
            home: Column(
              children: [
                BuildAvatar(
                  wh: 48,
                  size: 24,
                  decorationUrl: deco.imageUrl,
                ),
                BuildAvatar(
                  wh: 48,
                  size: 24,
                  isGroup: true,
                  decorationUrl: deco.imageUrl,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AnimatedSvgDecoration), findsOneWidget);
        expect(find.byType(SvgPicture), findsOneWidget);
      }, createHttpClient: _SvgHttpOverrides().createHttpClient);
    });
  });

  group('ParsedAnimatedSvg', () {
    test('parses CSS @keyframes, transform-origin, steps, reverse, multi-anim and ignores reduced-motion media', () {
      const sampleSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120" fill="none">
  <style>
    .ring { transform-origin: 60px 60px; animation: spin 10s linear infinite; }
    .flake { transform-origin: 22px 28px; animation: spin 8s linear reverse infinite, pulse 2s ease-in-out 0.5s infinite; }
    .jitter { transform-origin: 96px 30px; animation: pop 1s steps(2, end) infinite; }
    @keyframes spin { from { transform: rotate(0deg); } to { transform: rotate(360deg); } }
    @keyframes pulse { 0%, 100% { opacity: 0.5; transform: translateY(0px) scale(0.8); } 50% { opacity: 1; transform: translateY(-3px) scale(1.2); } }
    @keyframes pop { 0%, 100% { transform: scale(0.9); } 50% { transform: scale(1.1); } }
    @media (prefers-reduced-motion: reduce) { .ring, .flake, .jitter { animation: none; } }
  </style>
  <defs><linearGradient id="g"><stop offset="0%" stop-color="#fff"/></linearGradient></defs>
  <circle class="ring" cx="60" cy="60" r="49" stroke="url(#g)"/>
  <path d="M0 0L10 10" stroke="#fff"/>
  <g class="flake"><path d="M22 22V34"/></g>
  <circle class="jitter" cx="96" cy="30" r="4"/>
</svg>
''';

      final parsed = ParsedAnimatedSvg.parse(sampleSvg);
      expect(parsed.hasAnimations, isTrue);
      expect(parsed.viewBoxWidth, 120);
      expect(parsed.viewBoxHeight, 120);
      expect(parsed.layers.length, 4);

      // Layer 0: spinning ring
      expect(parsed.layers[0].isAnimated, isTrue);
      expect(parsed.layers[0].animations.single.evaluate(5.0).rotateDeg, closeTo(180.0, 0.1));

      // Layer 1: static path preserved in z-order
      expect(parsed.layers[1].isAnimated, isFalse);

      // Layer 2: flake with 2 animations (reverse spin + delayed pulse)
      expect(parsed.layers[2].originX, 22);
      expect(parsed.layers[2].originY, 28);
      expect(parsed.layers[2].animations.length, 2);
      expect(parsed.layers[2].animations[0].reverse, isTrue);
      expect(parsed.layers[2].animations[1].delaySeconds, 0.5);
      expect(parsed.layers[2].animations[1].evaluate(1.5).translateY, closeTo(-3.0, 0.01));

      // Layer 3: steps(2, end)
      expect(parsed.layers[3].animations.single.steps, 2);
    });
  });
}
