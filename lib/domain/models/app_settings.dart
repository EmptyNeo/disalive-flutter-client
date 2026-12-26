// lib/domain/models/app_settings.dart

import 'package:disalive/domain/enums/app_theme_mode.dart';

class AppSettings {
  static const String defaultDoubleTapReaction = ':heart:';

  final bool isVoiceHintShown;
  final AppThemeMode themeMode;
  final bool winterEffectsEnabled;
  final bool doubleTapReactionEnabled;
  final String doubleTapReaction;

  const AppSettings({
    this.isVoiceHintShown = false,
    this.themeMode = AppThemeMode.dark,
    this.winterEffectsEnabled = true,
    this.doubleTapReactionEnabled = true,
    this.doubleTapReaction = defaultDoubleTapReaction,
  });

  AppSettings copyWith({
    bool? isVoiceHintShown,
    AppThemeMode? themeMode,
    bool? winterEffectsEnabled,
    bool? doubleTapReactionEnabled,
    String? doubleTapReaction,
  }) {
    return AppSettings(
      isVoiceHintShown: isVoiceHintShown ?? this.isVoiceHintShown,
      themeMode: themeMode ?? this.themeMode,
      winterEffectsEnabled: winterEffectsEnabled ?? this.winterEffectsEnabled,
      doubleTapReactionEnabled:
          doubleTapReactionEnabled ?? this.doubleTapReactionEnabled,
      doubleTapReaction: doubleTapReaction ?? this.doubleTapReaction,
    );
  }
}
