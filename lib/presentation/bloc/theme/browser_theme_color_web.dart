import 'package:web/web.dart' as web;

void updateBrowserThemeColor(String color) {
  web.document.documentElement?.setAttribute(
    'style',
    'background-color: $color;',
  );
  web.document.body?.style.setProperty('background-color', color);

  final themeColor = web.document.querySelector('meta[name="theme-color"]');
  if (themeColor == null) {
    final meta = web.document.createElement('meta');
    meta.setAttribute('name', 'theme-color');
    meta.setAttribute('content', color);
    web.document.head?.append(meta);
    return;
  }
  themeColor.setAttribute('content', color);
}
