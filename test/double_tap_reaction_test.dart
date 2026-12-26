import 'package:disalive/data/repositories/setting_repository_impl.dart';
import 'package:disalive/domain/enums/app_theme_mode.dart';
import 'package:disalive/domain/models/app_settings.dart';
import 'package:disalive/presentation/bloc/theme/theme_cubit.dart';
import 'package:disalive/presentation/features/settings/screens/reaction_settings_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Double-tap reaction settings', () {
    test('SettingsRepositoryImpl persists double-tap reaction settings', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = SettingsRepositoryImpl(prefs);

      final initial = (await repo.getSettings())
          .getOrElse(() => throw StateError('expected right'));
      expect(initial.doubleTapReactionEnabled, isTrue);
      expect(initial.doubleTapReaction, AppSettings.defaultDoubleTapReaction);

      await repo.saveSettings(
        initial.copyWith(
          doubleTapReactionEnabled: false,
          doubleTapReaction: ':fire:',
        ),
      );

      final reloaded = (await repo.getSettings())
          .getOrElse(() => throw StateError('expected right'));
      expect(reloaded.doubleTapReactionEnabled, isFalse);
      expect(reloaded.doubleTapReaction, ':fire:');
    });

    test('ThemeCubit loads, updates, and preserves double-tap reaction across theme changes', () async {
      SharedPreferences.setMockInitialValues({
        'double_tap_reaction_enabled': true,
        'double_tap_reaction': ':joy:',
      });
      final prefs = await SharedPreferences.getInstance();
      final repo = SettingsRepositoryImpl(prefs);
      final cubit = ThemeCubit(repo);
      addTearDown(cubit.close);

      await cubit.loadTheme();
      expect(cubit.state.doubleTapReactionEnabled, isTrue);
      expect(cubit.state.doubleTapReaction, ':joy:');

      await cubit.setDoubleTapReaction(':fire:');
      expect(cubit.state.doubleTapReaction, ':fire:');

      await cubit.setDoubleTapReactionEnabled(false);
      expect(cubit.state.doubleTapReactionEnabled, isFalse);

      // Changing theme must not overwrite double-tap reaction settings
      await cubit.setTheme(AppThemeMode.amoled);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final persisted = (await repo.getSettings())
          .getOrElse(() => throw StateError('expected right'));
      expect(persisted.themeMode, AppThemeMode.amoled);
      expect(persisted.doubleTapReactionEnabled, isFalse);
      expect(persisted.doubleTapReaction, ':fire:');
    });

    testWidgets('ReactionSettingsScreen toggles switch and selects preset', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cubit = ThemeCubit(SettingsRepositoryImpl(prefs));
      addTearDown(cubit.close);

      await tester.pumpWidget(
        BlocProvider<ThemeCubit>.value(
          value: cubit,
          child: const CupertinoApp(
            home: ReactionSettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Select :fire: preset
      await tester.tap(find.byKey(const ValueKey('double_tap_preset_:fire:')));
      await tester.pumpAndSettle();
      expect(cubit.state.doubleTapReaction, ':fire:');

      // Disable double-tap reaction via CupertinoSwitch
      await tester.tap(find.byKey(const ValueKey('double_tap_reaction_switch')));
      await tester.pumpAndSettle();
      expect(cubit.state.doubleTapReactionEnabled, isFalse);
    });
  });
}
