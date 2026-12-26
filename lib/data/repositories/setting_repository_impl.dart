import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/app_theme_mode.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/app_settings.dart';
import 'package:disalive/domain/repositories/setting_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final SharedPreferences _preferences;
  static const String _keyVoiceHintShown = 'voice_hint_shown';
  static const String _keyThemeMode = 'theme_mode';
  static const String _keyWinterEffectsEnabled = 'winter_effects_enabled';
  static const String _keyDoubleTapReactionEnabled =
      'double_tap_reaction_enabled';
  static const String _keyDoubleTapReaction = 'double_tap_reaction';

  SettingsRepositoryImpl(this._preferences);

  @override
  Future<Either<Failure, AppSettings>> getSettings() async {
    try {
      final isShown = _preferences.getBool(_keyVoiceHintShown) ?? false;
      final themeMode = AppThemeMode.fromString(
        _preferences.getString(_keyThemeMode) ?? AppThemeMode.dark.value,
      );
      final winterEffectsEnabled =
          _preferences.getBool(_keyWinterEffectsEnabled) ?? true;
      final doubleTapReactionEnabled =
          _preferences.getBool(_keyDoubleTapReactionEnabled) ?? true;
      final rawReaction = _preferences.getString(_keyDoubleTapReaction)?.trim();
      final doubleTapReaction =
          (rawReaction != null && rawReaction.isNotEmpty)
          ? rawReaction
          : AppSettings.defaultDoubleTapReaction;
      return Right(
        AppSettings(
          isVoiceHintShown: isShown,
          themeMode: themeMode,
          winterEffectsEnabled: winterEffectsEnabled,
          doubleTapReactionEnabled: doubleTapReactionEnabled,
          doubleTapReaction: doubleTapReaction,
        ),
      );
    } catch (e) {
      return Left(CacheFailure('Failed to load settings: $e'));
    }
  }

  @override
  Future<Either<Failure, void>> saveSettings(AppSettings settings) async {
    try {
      await _preferences.setBool(_keyVoiceHintShown, settings.isVoiceHintShown);
      await _preferences.setString(_keyThemeMode, settings.themeMode.value);
      await _preferences.setBool(
        _keyWinterEffectsEnabled,
        settings.winterEffectsEnabled,
      );
      await _preferences.setBool(
        _keyDoubleTapReactionEnabled,
        settings.doubleTapReactionEnabled,
      );
      await _preferences.setString(
        _keyDoubleTapReaction,
        settings.doubleTapReaction,
      );
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure('Failed to save settings: $e'));
    }
  }
}
