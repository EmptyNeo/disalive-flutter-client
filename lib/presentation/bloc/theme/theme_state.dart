// lib/presentation/bloc/theme/theme_state.dart
import 'package:disalive/domain/enums/app_theme_mode.dart';
import 'package:flutter/cupertino.dart';

class ThemeState {
  final CupertinoThemeData themeData;
  final AppThemeMode themeMode;
  final bool winterEffectsEnabled;

  bool get isViceCity => themeMode == AppThemeMode.viceCity;

  ThemeState({
    required this.themeData,
    required this.themeMode,
    this.winterEffectsEnabled = true,
  });

  ThemeState copyWith({
    CupertinoThemeData? themeData,
    AppThemeMode? themeMode,
    bool? winterEffectsEnabled,
  }) {
    return ThemeState(
      themeData: themeData ?? this.themeData,
      themeMode: themeMode ?? this.themeMode,
      winterEffectsEnabled: winterEffectsEnabled ?? this.winterEffectsEnabled,
    );
  }
}
