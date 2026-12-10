import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/app_settings.dart';
import 'package:disalive/domain/repositories/setting_repository.dart';
import 'package:disalive/presentation/bloc/theme/theme_cubit.dart';
import 'package:disalive/presentation/features/settings/screens/theme_settings_screen.dart';
import 'package:disalive/presentation/widgets/winter/snowfall_overlay.dart';
import 'package:disalive/presentation/widgets/winter/winter_frost_decorator.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemorySettingsRepository implements SettingsRepository {
  AppSettings settings = const AppSettings();

  @override
  Future<Either<Failure, AppSettings>> getSettings() async => Right(settings);

  @override
  Future<Either<Failure, void>> saveSettings(AppSettings updated) async {
    settings = updated;
    return const Right(null);
  }
}

void main() {
  test('winter effects are enabled by default and toggle persists', () async {
    final repo = _InMemorySettingsRepository();
    final cubit = ThemeCubit(repo);
    addTearDown(cubit.close);

    expect(cubit.state.winterEffectsEnabled, isTrue);

    await cubit.setWinterEffectsEnabled(false);
    expect(cubit.state.winterEffectsEnabled, isFalse);
    expect(repo.settings.winterEffectsEnabled, isFalse);

    await cubit.setWinterEffectsEnabled(true);
    expect(cubit.state.winterEffectsEnabled, isTrue);
    expect(repo.settings.winterEffectsEnabled, isTrue);
  });

  testWidgets('ThemeSettingsScreen toggles winter effects via CupertinoSwitch', (
    tester,
  ) async {
    final repo = _InMemorySettingsRepository();
    final cubit = ThemeCubit(repo);
    addTearDown(cubit.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const CupertinoApp(home: ThemeSettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Зимние эффекты'), findsOneWidget);
    expect(find.byKey(const ValueKey('winter_snow_cap')), findsWidgets);
    expect(find.byKey(const ValueKey('winter_frost_overlay')), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('winter_effects_switch')));
    await tester.pumpAndSettle();

    expect(cubit.state.winterEffectsEnabled, isFalse);
    expect(find.byKey(const ValueKey('winter_snow_cap')), findsNothing);
    expect(find.byKey(const ValueKey('winter_frost_overlay')), findsNothing);
  });

  testWidgets('SnowfallOverlay and WinterFrostDecorator respect enabled state', (
    tester,
  ) async {
    await tester.pumpWidget(
      const CupertinoApp(
        home: Stack(
          children: [
            Center(
              child: WinterFrostDecorator(
                enabledOverride: true,
                child: SizedBox(width: 240, height: 48),
              ),
            ),
            Positioned.fill(child: SnowfallOverlay(enabled: true)),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const ValueKey('winter_snowfall_overlay')), findsOneWidget);
    expect(find.byKey(const ValueKey('winter_snow_cap')), findsOneWidget);
    expect(find.byKey(const ValueKey('winter_frost_overlay')), findsOneWidget);

    // Toggling off and back on must reuse the single Ticker without assertion.
    await tester.pumpWidget(
      const CupertinoApp(
        home: Stack(
          children: [
            Positioned.fill(child: SnowfallOverlay(enabled: false)),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('winter_snowfall_overlay')), findsNothing);

    await tester.pumpWidget(
      const CupertinoApp(
        home: Stack(
          children: [
            Positioned.fill(child: SnowfallOverlay(enabled: true)),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const ValueKey('winter_snowfall_overlay')), findsOneWidget);
  });
}
