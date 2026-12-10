class InviteDeepLink {
  static const String scheme = 'disalive';
  static const String host = 'invite';

  static Uri forCode(String code) =>
      Uri(scheme: scheme, host: host, pathSegments: [code]);

  static String? codeFrom(Uri uri) {
    if (uri.scheme != scheme || uri.host != host) return null;
    if (uri.pathSegments.length != 1) return null;
    final code = uri.pathSegments.single;
    if (code.isEmpty || code.trim() != code) return null;
    return code;
  }
}
