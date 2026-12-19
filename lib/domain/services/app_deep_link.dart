import 'package:equatable/equatable.dart';

sealed class AppDeepLinkTarget extends Equatable {
  const AppDeepLinkTarget();
}

final class ProfileDeepLinkTarget extends AppDeepLinkTarget {
  const ProfileDeepLinkTarget(this.username);

  final String username;

  @override
  List<Object?> get props => [username];
}

final class InviteDeepLinkTarget extends AppDeepLinkTarget {
  const InviteDeepLinkTarget(this.code);

  final String code;

  @override
  List<Object?> get props => [code];
}

final class BotDeepLinkTarget extends AppDeepLinkTarget {
  const BotDeepLinkTarget(this.username, {this.startPayload});

  final String username;
  final String? startPayload;

  @override
  List<Object?> get props => [username, startPayload];
}

final class StickerPackDeepLinkTarget extends AppDeepLinkTarget {
  const StickerPackDeepLinkTarget(this.packId);

  final int packId;

  @override
  List<Object?> get props => [packId];
}

final class ConnectionCallbackDeepLinkTarget extends AppDeepLinkTarget {
  const ConnectionCallbackDeepLinkTarget({
    required this.status,
    this.platform,
    this.message,
  });

  final String status;
  final String? platform;
  final String? message;

  bool get isSuccess => status.toLowerCase() == 'ok';

  @override
  List<Object?> get props => [status, platform, message];
}

class AppDeepLink {
  static const String scheme = 'disalive';
  static final RegExp _validStartPayload = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');

  /// Normalizes a `disalive://...` URI or a web hash URL (`/#/...`) into a
  /// Flutter route path such as `/profiles/neo` or `/bot/tee7?start=abc`.
  static String? routeFromUri(Uri uri) {
    if (uri.scheme == scheme) {
      if (uri.host.isEmpty) return null;
      return '/${uri.host}${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}';
    }
    if (uri.fragment.isNotEmpty) {
      final fragment = uri.fragment.trim();
      if (fragment.isEmpty) return null;
      return fragment.startsWith('/') ? fragment : '/$fragment';
    }
    return null;
  }

  static AppDeepLinkTarget? parseUri(Uri uri) {
    final route = routeFromUri(uri);
    if (route == null) return null;
    return parseRoute(route);
  }

  static AppDeepLinkTarget? parseRoute(String route) {
    final trimmed = route.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    final uri = Uri.tryParse(normalized);
    if (uri == null) return null;

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length != 2) return null;

    final section = segments[0].toLowerCase();
    final value = segments[1];
    if (value.isEmpty || value.trim() != value) return null;

    switch (section) {
      case 'profiles':
        return ProfileDeepLinkTarget(value);
      case 'invite':
        return InviteDeepLinkTarget(value);
      case 'bot':
        final rawStart = uri.queryParameters['start']?.trim();
        final startPayload =
            rawStart != null && _validStartPayload.hasMatch(rawStart)
            ? rawStart
            : null;
        return BotDeepLinkTarget(value, startPayload: startPayload);
      case 'addstickers':
        final packId = int.tryParse(value);
        if (packId == null || packId <= 0) return null;
        return StickerPackDeepLinkTarget(packId);
      case 'connections':
        if (value.toLowerCase() != 'callback') return null;
        final rawStatus =
            uri.queryParameters['status']?.trim().toLowerCase() ?? '';
        final status = rawStatus == 'ok' ? 'ok' : 'error';
        final rawPlatform = uri.queryParameters['platform']?.trim();
        final rawMessage = uri.queryParameters['message']?.trim();
        return ConnectionCallbackDeepLinkTarget(
          status: status,
          platform: rawPlatform != null && rawPlatform.isNotEmpty
              ? rawPlatform.toLowerCase()
              : null,
          message: rawMessage != null && rawMessage.isNotEmpty
              ? rawMessage
              : null,
        );
      default:
        return null;
    }
  }
}
