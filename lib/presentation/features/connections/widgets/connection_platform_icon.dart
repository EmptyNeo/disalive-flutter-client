import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/connection_platform.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ConnectionPlatformIcon extends StatelessWidget {
  const ConnectionPlatformIcon({
    super.key,
    required this.platform,
    this.size = 24,
  });

  final ConnectionPlatform platform;
  final double size;

  static String _colorToHex(Color color) {
    final r = (color.r * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    final g = (color.g * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    final b = (color.b * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }

  @override
  Widget build(BuildContext context) {
    final textHex = _colorToHex(AppColors.white);

    if (platform == ConnectionPlatform.boosty) {
      return SvgPicture.asset(
        'assets/icons/boosty.svg',
        width: size,
        height: size,
      );
    }

    if (platform == ConnectionPlatform.unknown) {
      return Icon(
        CupertinoIcons.link,
        size: size,
        color: AppColors.blurple,
      );
    }

    return SvgPicture.string(
      _svgFor(platform, textHex),
      width: size,
      height: size,
    );
  }

  static String _svgFor(ConnectionPlatform platform, String textHex) {
    switch (platform) {
      case ConnectionPlatform.youtube:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="#FF0000" d="M23.498 6.186a3.016 3.016 0 0 0-2.122-2.136C19.505 3.545 12 3.545 12 3.545s-7.505 0-9.377.505A3.017 3.017 0 0 0 .502 6.186C0 8.07 0 12 0 12s0 3.93.502 5.814a3.016 3.016 0 0 0 2.122 2.136c1.871.505 9.376.505 9.376.505s7.505 0 9.377-.505a3.015 3.015 0 0 0 2.122-2.136C24 15.93 24 12 24 12s0-3.93-.502-5.814z"/>
  <path fill="#FFFFFF" d="M9.545 15.568V8.432L15.818 12l-6.273 3.568z"/>
</svg>''';

      case ConnectionPlatform.twitch:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="#9146FF" d="M3.5 1L1 4.5v15h5.2V23l3.5-3.5h2.8L22 10V1H3.5zm16.3 8.2l-3.4 3.4h-3.4l-2.9 2.9v-2.9H6.2V3.2h13.6v6z"/>
  <rect x="14.5" y="5.8" width="2" height="5.2" fill="#9146FF"/>
  <rect x="10.2" y="5.8" width="2" height="5.2" fill="#9146FF"/>
</svg>''';

      case ConnectionPlatform.telegram:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <circle cx="12" cy="12" r="12" fill="#26A5E4"/>
  <path fill="#FFFFFF" d="M17.9 6.8l-2.1 10.1c-.16.71-.58.88-1.18.55l-3.26-2.4-1.57 1.51c-.17.17-.32.32-.66.32l.24-3.32 6.04-5.46c.26-.23-.06-.36-.4-.13l-7.47 4.7-3.22-1c-.7-.22-.71-.7.15-1.03l12.57-4.85c.58-.21 1.09.14.86 1.01z"/>
</svg>''';

      case ConnectionPlatform.vk:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <rect width="24" height="24" rx="5.5" fill="#0077FF"/>
  <path fill="#FFFFFF" d="M12.78 16.95c-5.47 0-8.59-3.75-8.72-9.99h2.74c.09 4.58 2.11 6.52 3.71 6.92V6.96h2.58v3.95c1.58-.17 3.24-1.97 3.8-3.95h2.58c-.43 2.44-2.23 4.24-3.51 4.98 1.28.6 3.33 2.17 4.11 5.01h-2.84c-.61-1.9-2.13-3.37-4.14-3.57v3.57h-.31z"/>
</svg>''';

      case ConnectionPlatform.github:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="$textHex" d="M12 .5C5.65.5.5 5.65.5 12c0 5.08 3.29 9.39 7.86 10.91.58.11.79-.25.79-.56 0-.28-.01-1.02-.02-2-3.2.69-3.88-1.54-3.88-1.54-.52-1.33-1.28-1.69-1.28-1.69-1.05-.71.08-.7.08-.7 1.16.08 1.77 1.19 1.77 1.19 1.03 1.76 2.7 1.25 3.36.96.1-.75.4-1.25.73-1.54-2.55-.29-5.24-1.28-5.24-5.69 0-1.26.45-2.28 1.19-3.09-.12-.29-.52-1.46.11-3.05 0 0 .97-.31 3.18 1.18a11.1 11.1 0 0 1 5.78 0c2.21-1.49 3.18-1.18 3.18-1.18.63 1.59.23 2.76.11 3.05.74.81 1.19 1.83 1.19 3.09 0 4.42-2.69 5.39-5.26 5.68.41.36.78 1.06.78 2.14 0 1.54-.01 2.79-.01 3.17 0 .31.21.68.8.56A11.51 11.51 0 0 0 23.5 12C23.5 5.65 18.35.5 12 .5z"/>
</svg>''';

      case ConnectionPlatform.steam:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <defs>
    <linearGradient id="steamGrad" x1="0%" y1="0%" x2="0%" y2="100%">
      <stop offset="0%" stop-color="#111D2E"/>
      <stop offset="45%" stop-color="#0A1B48"/>
      <stop offset="78%" stop-color="#144B7E"/>
      <stop offset="100%" stop-color="#1387B8"/>
    </linearGradient>
  </defs>
  <circle cx="12" cy="12" r="11.5" fill="url(#steamGrad)"/>
  <path fill="#FFFFFF" d="M16.1 7.2a3.3 3.3 0 0 0-3.3 3.24l-2.3 3.32a2.6 2.6 0 0 0-1.47.27l-7.2-2.97a11.5 11.5 0 0 0 .93 3.22l4.86 2a2.6 2.6 0 0 0 5.03-.42l3.27-2.34a3.3 3.3 0 1 0 .18-6.32zm-6.4 9.7a1.7 1.7 0 0 1-1.57-1.05l1.02.42a1.25 1.25 0 1 0 .96-2.31l-1.05-.44a1.7 1.7 0 1 1 .64 3.38zm6.4-4.2a2.1 2.1 0 1 1 2.1-2.1 2.1 2.1 0 0 1-2.1 2.1zm0-3.4a1.3 1.3 0 1 0 1.3 1.3 1.3 1.3 0 0 0-1.3-1.3z"/>
</svg>''';

      case ConnectionPlatform.spotify:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <circle cx="12" cy="12" r="11.5" fill="#1DB954"/>
  <path fill="none" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round" d="M6.4 9.4c3.6-1.1 7.9-.8 11.3 1.1"/>
  <path fill="none" stroke="#FFFFFF" stroke-width="1.55" stroke-linecap="round" d="M7.3 12.7c3-.9 6.6-.6 9.4 1"/>
  <path fill="none" stroke="#FFFFFF" stroke-width="1.35" stroke-linecap="round" d="M8.1 15.8c2.4-.7 5.2-.5 7.5.8"/>
</svg>''';

      case ConnectionPlatform.x:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="$textHex" d="M18.244 2.25h3.308l-7.227 8.26 8.502 11.24H16.17l-5.214-6.817L4.99 21.75H1.68l7.73-8.835L1.254 2.25H8.08l4.713 6.231zm-1.161 17.52h1.833L7.084 4.126H5.117z"/>
</svg>''';

      case ConnectionPlatform.tiktok:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="#25F4EE" d="M15.1 2.2h-2.5v12.1a2.7 2.7 0 1 1-1.9-2.6V9.1a5.3 5.3 0 1 0 4.4 5.2V8.2a7.1 7.1 0 0 0 4.2 1.4V7.1a4.6 4.6 0 0 1-4.2-4.9z"/>
  <path fill="#FE2C55" d="M16.5 3.4H14v12.1a2.7 2.7 0 1 1-1.9-2.6v-2.6a5.3 5.3 0 1 0 4.4 5.2V9.4a7.1 7.1 0 0 0 4.2 1.4V8.3a4.6 4.6 0 0 1-4.2-4.9z"/>
  <path fill="$textHex" d="M15.8 2.8h-2.5v12.1a2.7 2.7 0 1 1-1.9-2.6V9.7a5.3 5.3 0 1 0 4.4 5.2V8.8A7.1 7.1 0 0 0 20 10.2V7.7a4.6 4.6 0 0 1-4.2-4.9z"/>
</svg>''';

      case ConnectionPlatform.kick:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <rect width="24" height="24" rx="5.5" fill="#111417"/>
  <path fill="#53FC18" d="M5.5 4.5h4.2v4.8h1.8V7.2h1.9V4.5h5.1v4.4h-1.9v2h-1.8v2.2h1.8v2h1.9v4.4h-5.1v-2.7h-1.9v-2.1H9.7v4.8H5.5V4.5z"/>
</svg>''';

      case ConnectionPlatform.reddit:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <circle cx="12" cy="12" r="11.5" fill="#FF4500"/>
  <path fill="#FFFFFF" d="M19.2 12.1a1.55 1.55 0 0 0-2.63-1.12 7.6 7.6 0 0 0-4.13-1.3l.7-3.3 2.29.49a1.1 1.1 0 1 0 .14-.8l-2.65-.56a.42.42 0 0 0-.5.32l-.79 3.74a7.6 7.6 0 0 0-4.21 1.3A1.55 1.55 0 1 0 5.7 13.4a3.1 3.1 0 0 0-.04.48c0 2.46 2.86 4.45 6.39 4.45s6.39-1.99 6.39-4.45c0-.16-.01-.32-.04-.48.49-.26.8-.75.8-1.3z"/>
  <circle cx="9.6" cy="13.2" r="1.05" fill="#FF4500"/>
  <circle cx="14.4" cy="13.2" r="1.05" fill="#FF4500"/>
  <path fill="none" stroke="#FF4500" stroke-width="1.05" stroke-linecap="round" d="M9.4 15.8c.75.7 1.65 1 2.6 1s1.85-.3 2.6-1"/>
</svg>''';

      case ConnectionPlatform.roblox:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="$textHex" fill-rule="evenodd" d="M6.4 1.8l15.8 4.2-4.2 15.8L2.2 17.6 6.4 1.8zm4.7 7.6l-1.4 5.1 5.1 1.4 1.4-5.1-5.1-1.4z"/>
</svg>''';

      case ConnectionPlatform.epicGames:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="$textHex" fill-rule="evenodd" d="M4.2 2h15.6c1 0 1.7.8 1.7 1.7v12.8c0 .8-.4 1.5-1.1 1.9l-7.5 3.5c-.6.3-1.2.3-1.8 0l-7.5-3.5c-.7-.4-1.1-1.1-1.1-1.9V3.7C2.5 2.8 3.2 2 4.2 2zm3.3 4.2v9.4h9v-2h-6.4v-1.8h5.4v-1.9h-5.4V8.2h6.3v-2H7.5z"/>
</svg>''';

      case ConnectionPlatform.playstation:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="#0070D1" d="M9.4 4.2v14.9l3.1 1.1V8.6c0-.5.2-.9.6-.8.5.1.7.6.7 1.2v4.6c2.2 1.1 4.1 0 4.1-2.9 0-2.8-1.1-4.1-3.9-5.1L9.4 4.2zM1.5 16.5c-.9.5-1 1.6.1 2 1.8.6 3.7.7 5.5.1l1.5-.5v-2.1l-2.6.9c-.8.3-1.5.2-1.7-.1-.2-.3.2-.7 1-.9l3.3-1.2v-2.2l-5.7 2c-.5.2-1 .5-1.4 1zm19.9-1.1c-1.7-.6-3.7-.7-5.5-.1l-2.3.8v2.1l3.6-1.3c.8-.3 1.5-.2 1.7.1.2.3-.2.7-1 .9l-4.3 1.5v2.1l6.8-2.4c1.6-.6 2.6-1.5 2.2-2.6-.2-.5-.6-.9-1.2-1.1z"/>
</svg>''';

      case ConnectionPlatform.xbox:
        return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <circle cx="12" cy="12" r="11.5" fill="#107C10"/>
  <path fill="#FFFFFF" d="M6.4 5.7c1.6.6 3.7 1.9 5.6 3.6 1.9-1.7 4-3 5.6-3.6-1.6-1.2-3.5-1.9-5.6-1.9s-4 .7-5.6 1.9zm-2.3 2.5C2.8 9.9 2.2 12 2.5 14.3c.3 1.9 1.1 3.6 2.3 4.8.7-2.6 2.7-5.7 5.3-8.1C7.8 9.1 5.7 8.2 4.1 8.2zm15.8 0c-1.6 0-3.7.9-6 2.8 2.6 2.4 4.6 5.5 5.3 8.1 1.2-1.2 2-2.9 2.3-4.8.3-2.3-.3-4.4-1.6-6.1zM12 12.6c-2.3 2.2-4.2 5-4.9 7.3 1.5.9 3.1 1.3 4.9 1.3s3.4-.4 4.9-1.3c-.7-2.3-2.6-5.1-4.9-7.3z"/>
</svg>''';

      case ConnectionPlatform.boosty:
      case ConnectionPlatform.unknown:
        return '';
    }
  }
}
