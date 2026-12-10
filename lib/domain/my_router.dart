class MyRouter {
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';
  static const String resetPassword = '/resetPassword';

  static const String profilesPrefix = '/profiles/';
  static const String invitePrefix = '/invite/';
  static const String botPrefix = '/bot/';
  static const String addStickersPrefix = '/addstickers/';

  static String profileRoute(String username) =>
      '$profilesPrefix${Uri.encodeComponent(username)}';

  static String inviteRoute(String code) =>
      '$invitePrefix${Uri.encodeComponent(code)}';

  static String botRoute(String username, {String? startPayload}) {
    final base = '$botPrefix${Uri.encodeComponent(username)}';
    final trimmed = startPayload?.trim();
    if (trimmed == null || trimmed.isEmpty) return base;
    return '$base?start=${Uri.encodeQueryComponent(trimmed)}';
  }

  static String addStickersRoute(int packId) => '$addStickersPrefix$packId';
}
