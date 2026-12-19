import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/data/network/cert_http_overrides.dart';
import 'package:disalive/domain/models/chat.dart';
import 'package:disalive/domain/my_router.dart';
import 'package:disalive/domain/repositories/bot_repository.dart';
import 'package:disalive/domain/repositories/chat_repository.dart';
import 'package:disalive/domain/repositories/connections_repository.dart';
import 'package:disalive/domain/repositories/sticker_pack_repository.dart';
import 'package:disalive/domain/services/app_deep_link.dart';
import 'package:disalive/domain/services/connections_oauth_bus.dart';
import 'package:disalive/domain/services/emojis_handler.dart';
import 'package:disalive/domain/services/push_notification_service.dart';
import 'package:disalive/presentation/bloc/auth/auth_bloc.dart';
import 'package:disalive/presentation/bloc/theme/theme_cubit.dart';
import 'package:disalive/presentation/bloc/theme/theme_state.dart';
import 'package:disalive/presentation/features/chat/bloc/chat_bloc.dart';
import 'package:disalive/presentation/features/chat/chat_screen.dart';
import 'package:disalive/presentation/features/home/home_screen.dart';
import 'package:disalive/presentation/features/invites/widgets/invite_deep_link_sheet.dart';
import 'package:disalive/presentation/features/login.dart';
import 'package:disalive/presentation/features/profile/user_profile_screen.dart';
import 'package:disalive/presentation/features/register/register_screen.dart';
import 'package:disalive/presentation/features/reset/reset_password_screen.dart';
import 'package:disalive/presentation/features/stickers/widgets/sticker_pack_view_bottom_sheet.dart';
import 'package:disalive/presentation/features/updates/app_update_progress_overlay.dart';
import 'package:disalive/presentation/features/updates/app_update_sheet.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:disalive/presentation/widgets/winter/snowfall_overlay.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'presentation/features/splash/splash_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appLinks = kIsWeb ? null : AppLinks();

  if (!kIsWeb) {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    await PushNotificationService().init();
    await CertHttpOverrides.init();
  }

  await setupDependencies();

  runApp(DisaliveApp(appLinks: appLinks));

  unawaited(EmojisHandler.instance.initialize());
}

class DisaliveApp extends StatefulWidget {
  const DisaliveApp({super.key, this.appLinks});

  final AppLinks? appLinks;

  @override
  State<DisaliveApp> createState() => _DisaliveAppState();
}

class _DisaliveAppState extends State<DisaliveApp> {
  late final AuthBloc _authBloc = sl<AuthBloc>()..add(CheckAuthStatus());
  StreamSubscription<Uri>? _linkSubscription;
  AppDeepLinkTarget? _pendingTarget;
  bool _navigationScheduled = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _onLink(Uri.base);
    } else {
      _linkSubscription = (widget.appLinks ?? AppLinks()).uriLinkStream.listen(
        _onLink,
      );
    }
  }

  void _onLink(Uri uri) {
    final target = AppDeepLink.parseUri(uri);
    if (target == null) return;
    _queueTarget(target);
  }

  void _queueTarget(AppDeepLinkTarget target) {
    _pendingTarget = target;
    _schedulePendingNavigation();
  }

  void _schedulePendingNavigation() {
    if (_navigationScheduled || _pendingTarget == null) return;
    _navigationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _navigationScheduled = false;
      if (!mounted || _pendingTarget == null) return;
      if (_authBloc.state is! AuthAuthenticated) return;

      final homeContext = HomeScreen.scopeContext;
      if (homeContext == null || !homeContext.mounted) return;

      final target = _pendingTarget!;
      _pendingTarget = null;
      unawaited(_openTarget(homeContext, target));
    });
  }

  Future<void> _openTarget(
    BuildContext homeContext,
    AppDeepLinkTarget target,
  ) async {
    switch (target) {
      case ProfileDeepLinkTarget(:final username):
        await UserProfileScreen.open(homeContext, username: username);
      case InviteDeepLinkTarget(:final code):
        await InviteDeepLinkSheet.show(homeContext, code: code);
      case BotDeepLinkTarget(:final username, :final startPayload):
        await _openBotChat(
          homeContext,
          username: username,
          startPayload: startPayload,
        );
      case StickerPackDeepLinkTarget(:final packId):
        await _openStickerPack(homeContext, packId);
      case ConnectionCallbackDeepLinkTarget():
        _handleConnectionCallback(homeContext, target);
    }
  }

  void _handleConnectionCallback(
    BuildContext homeContext,
    ConnectionCallbackDeepLinkTarget target,
  ) {
    final bus = sl.isRegistered<ConnectionsOAuthBus>()
        ? sl<ConnectionsOAuthBus>()
        : null;
    final hasActiveListener = bus?.hasListeners ?? false;

    if (bus != null) {
      bus.emit(target);
    }

    if (!hasActiveListener) {
      if (target.isSuccess && sl.isRegistered<ConnectionsRepository>()) {
        sl<ConnectionsRepository>().clearCache();
      }
      final text = (target.message != null && target.message!.isNotEmpty)
          ? target.message!
          : (target.isSuccess
                ? 'Аккаунт успешно подключён'
                : 'Не удалось подключить аккаунт');
      if (homeContext.mounted) {
        CustomToast.open(
          context: homeContext,
          icon: target.isSuccess
              ? CupertinoIcons.checkmark_alt_circle_fill
              : CupertinoIcons.exclamationmark_circle_fill,
          color: target.isSuccess ? AppColors.green : AppColors.errorRed,
          message: text,
        );
      }
    }
  }

  Future<void> _openBotChat(
    BuildContext homeContext, {
    required String username,
    String? startPayload,
  }) async {
    final result = await sl<BotRepository>().openChat(username: username);
    if (!homeContext.mounted) return;
    result.fold(
      (failure) => CustomToast.open(
        context: homeContext,
        message: failure.message,
      ),
      (chat) {
        final cached = sl.isRegistered<ChatRepository>()
            ? sl<ChatRepository>().getCached()
            : const <Chat>[];
        final resolved =
            cached.where((item) => item.id == chat.id).firstOrNull ?? chat;
        try {
          homeContext.read<ChatBloc>().add(GetChats());
        } catch (_) {}
        ChatScreen.open(
          homeContext,
          resolved,
          false,
          initialBotStartPayload: startPayload,
        );
      },
    );
  }

  Future<void> _openStickerPack(BuildContext homeContext, int packId) async {
    final result = await sl<StickerPackRepository>().getById(packId, 0, 100);
    if (!homeContext.mounted) return;
    result.fold(
      (failure) => CustomToast.open(
        context: homeContext,
        message: failure.message,
      ),
      (pack) {
        if (pack == null) {
          CustomToast.open(
            context: homeContext,
            message: 'Набор стикеров не найден',
          );
          return;
        }
        StickerPackViewBottomSheet.open(
          homeContext,
          pack: pack,
          onStickerTap: (_) {},
        );
      },
    );
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>(create: (_) => sl<ThemeCubit>()..loadTheme()),
        BlocProvider<AuthBloc>(create: (_) => _authBloc),
      ],
      child: BlocBuilder<ThemeCubit, ThemeState>(
        builder: (context, themeState) {
          return BlocBuilder<AuthBloc, AuthState>(
            buildWhen: (_, state) =>
                state is AuthAuthenticated || state is AuthUnauthenticated,
            builder: (context, authState) {
              if (authState is AuthAuthenticated) {
                _schedulePendingNavigation();
              }
              return CupertinoApp(
                navigatorKey: navigatorKey,
                title: 'Disalive',
                theme: themeState.themeData,
                debugShowCheckedModeBanner: false,
                builder: (context, child) => Stack(
                  children: [
                    ?child,
                    Positioned.fill(
                      child: SnowfallOverlay(
                        enabled: themeState.winterEffectsEnabled,
                      ),
                    ),
                    AppUpdateProgressOverlay(
                      onTapOpenSheet: (update) {
                        final navContext = navigatorKey.currentContext;
                        if (navContext == null) return;
                        unawaited(showAppUpdateSheet(navContext, update));
                      },
                    ),
                  ],
                ),
                home: _getPage(authState),
                routes: {
                  MyRouter.home: (context) => HomeScreen(),
                  MyRouter.login: (context) => LoginScreen(),
                  MyRouter.register: (context) => RegisterScreen(),
                  MyRouter.resetPassword: (context) => ResetPasswordScreen(),
                },
                onGenerateRoute: (settings) {
                  final name = settings.name;
                  if (name != null) {
                    final target = AppDeepLink.parseRoute(name);
                    if (target != null) {
                      _queueTarget(target);
                      return CupertinoPageRoute<void>(
                        settings: settings,
                        builder: (_) => _getPage(authState),
                      );
                    }
                  }
                  return null;
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _getPage(AuthState state) {
    if (state is AuthLoading || state is AuthInitial) {
      return const SplashScreen();
    }

    if (state is AuthAuthenticated) {
      return const HomeScreen();
    }

    return const LoginScreen();
  }
}
