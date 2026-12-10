// lib/domain/models/app_settings.dart

import 'package:disalive/domain/enums/app_theme_mode.dart';

class AppSettings {
  final bool isVoiceHintShown;
  final AppThemeMode themeMode;
  final bool winterEffectsEnabled;

  const AppSettings({
    this.isVoiceHintShown = false,
    this.themeMode = AppThemeMode.dark,
    this.winterEffectsEnabled = true,
  });

  AppSettings copyWith({
    bool? isVoiceHintShown,
    AppThemeMode? themeMode,
    bool? winterEffectsEnabled,
  }) {
    return AppSettings(
      isVoiceHintShown: isVoiceHintShown ?? this.isVoiceHintShown,
      themeMode: themeMode ?? this.themeMode,
      winterEffectsEnabled: winterEffectsEnabled ?? this.winterEffectsEnabled,
    );
  }
}
