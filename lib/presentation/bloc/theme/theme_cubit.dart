// lib/presentation/bloc/theme/theme_cubit.dart
import 'package:disalive/presentation/bloc/theme/theme_state.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/repositories/setting_repository.dart';
import 'package:disalive/domain/enums/app_theme_mode.dart';
import 'package:flutter/foundation.dart';
import 'package:disalive/presentation/bloc/theme/browser_theme_color_stub.dart'
    if (dart.library.js_interop) 'package:disalive/presentation/bloc/theme/browser_theme_color_web.dart';

class ThemeCubit extends Cubit<ThemeState> {
  final SettingsRepository _settingsRepository;

  ThemeCubit(this._settingsRepository)
    : super(
        ThemeState(
          themeData: AppTheme.darkTheme,
          themeMode: AppThemeMode.system,
          winterEffectsEnabled: true,
        ),
      );

  Future<void> loadTheme() async {
    final result = await _settingsRepository.getSettings();

    result.fold(
      (failure) {
        final brightness =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
        final isDark = brightness == Brightness.dark;
        _applyTheme(AppThemeMode.system, isDark, winterEffectsEnabled: true);
      },
      (settings) {
        final brightness =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
        final isSystemDark = brightness == Brightness.dark;

        final isDark = settings.themeMode == AppThemeMode.system
            ? isSystemDark
            : (settings.themeMode == AppThemeMode.dark ||
                  settings.themeMode == AppThemeMode.amoled ||
                  settings.themeMode == AppThemeMode.viceCity);

        _applyTheme(
          settings.themeMode,
          isDark,
          winterEffectsEnabled: settings.winterEffectsEnabled,
          doubleTapReactionEnabled: settings.doubleTapReactionEnabled,
          doubleTapReaction: settings.doubleTapReaction,
        );
      },
    );
  }

  Future<void> setTheme(AppThemeMode newMode) async {
    final settingsResult = await _settingsRepository.getSettings();
    settingsResult.fold((failure) => null, (settings) async {
      final brightness =
          WidgetsBinding.instance.platformDispatcher.platformBrightness;
      final isSystemDark = brightness == Brightness.dark;

      final isDark = newMode == AppThemeMode.system
          ? isSystemDark
          : (newMode == AppThemeMode.dark ||
                newMode == AppThemeMode.amoled ||
                newMode == AppThemeMode.viceCity);

      _applyTheme(
        newMode,
        isDark,
        winterEffectsEnabled: settings.winterEffectsEnabled,
        doubleTapReactionEnabled: settings.doubleTapReactionEnabled,
        doubleTapReaction: settings.doubleTapReaction,
      );

      final result = await _settingsRepository.saveSettings(
        settings.copyWith(themeMode: newMode),
      );

      result.fold(
        (failure) => null,
        (_) => emit(state.copyWith(themeMode: newMode)),
      );
    });
  }

  Future<void> setWinterEffectsEnabled(bool enabled) async {
    emit(state.copyWith(winterEffectsEnabled: enabled));
    final settingsResult = await _settingsRepository.getSettings();
    await settingsResult.fold((_) async {}, (settings) async {
      await _settingsRepository.saveSettings(
        settings.copyWith(winterEffectsEnabled: enabled),
      );
    });
  }

  Future<void> setDoubleTapReactionEnabled(bool enabled) async {
    emit(state.copyWith(doubleTapReactionEnabled: enabled));
    final settingsResult = await _settingsRepository.getSettings();
    await settingsResult.fold((_) async {}, (settings) async {
      await _settingsRepository.saveSettings(
        settings.copyWith(doubleTapReactionEnabled: enabled),
      );
    });
  }

  Future<void> setDoubleTapReaction(String reactionToken) async {
    final trimmed = reactionToken.trim();
    if (trimmed.isEmpty) return;
    emit(state.copyWith(doubleTapReaction: trimmed));
    final settingsResult = await _settingsRepository.getSettings();
    await settingsResult.fold((_) async {}, (settings) async {
      await _settingsRepository.saveSettings(
        settings.copyWith(doubleTapReaction: trimmed),
      );
    });
  }

  void _applyTheme(
    AppThemeMode mode,
    bool isDark, {
    required bool winterEffectsEnabled,
    bool? doubleTapReactionEnabled,
    String? doubleTapReaction,
  }) {
    AppColors.setThemeMode(
      isDark,
      isAmoled: mode == AppThemeMode.amoled,
      isViceCity: mode == AppThemeMode.viceCity,
    );
    if (kIsWeb) {
      final rgb = AppColors.mainBackground.toARGB32() & 0x00FFFFFF;
      final color = '#${rgb.toRadixString(16).padLeft(6, '0')}';
      updateBrowserThemeColor(color);
    }

    CupertinoThemeData theme;
    switch (mode) {
      case AppThemeMode.light:
        theme = AppTheme.lightTheme;
        break;
      case AppThemeMode.amoled:
        theme = AppTheme.amoledTheme;
        break;
      case AppThemeMode.viceCity:
        theme = AppTheme.viceCityTheme;
        break;
      case AppThemeMode.dark:
      case AppThemeMode.system:
        theme = isDark ? AppTheme.darkTheme : AppTheme.lightTheme;
        break;
    }

    emit(
      ThemeState(
        themeData: theme,
        themeMode: mode,
        winterEffectsEnabled: winterEffectsEnabled,
        doubleTapReactionEnabled:
            doubleTapReactionEnabled ?? state.doubleTapReactionEnabled,
        doubleTapReaction: doubleTapReaction ?? state.doubleTapReaction,
      ),
    );
  }
}
