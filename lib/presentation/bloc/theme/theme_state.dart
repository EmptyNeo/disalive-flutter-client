// lib/presentation/bloc/theme/theme_state.dart
import 'package:disalive/domain/enums/app_theme_mode.dart';
import 'package:disalive/domain/models/app_settings.dart';
import 'package:flutter/cupertino.dart';

class ThemeState {
  final CupertinoThemeData themeData;
  final AppThemeMode themeMode;
  final bool winterEffectsEnabled;
  final bool doubleTapReactionEnabled;
  final String doubleTapReaction;

  bool get isViceCity => themeMode == AppThemeMode.viceCity;

  ThemeState({
    required this.themeData,
    required this.themeMode,
    this.winterEffectsEnabled = true,
    this.doubleTapReactionEnabled = true,
    this.doubleTapReaction = AppSettings.defaultDoubleTapReaction,
  });

  ThemeState copyWith({
    CupertinoThemeData? themeData,
    AppThemeMode? themeMode,
    bool? winterEffectsEnabled,
    bool? doubleTapReactionEnabled,
    String? doubleTapReaction,
  }) {
    return ThemeState(
      themeData: themeData ?? this.themeData,
      themeMode: themeMode ?? this.themeMode,
      winterEffectsEnabled: winterEffectsEnabled ?? this.winterEffectsEnabled,
      doubleTapReactionEnabled:
          doubleTapReactionEnabled ?? this.doubleTapReactionEnabled,
      doubleTapReaction: doubleTapReaction ?? this.doubleTapReaction,
    );
  }
}
