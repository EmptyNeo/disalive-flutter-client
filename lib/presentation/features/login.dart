// lib/presentation/screens/login_screen.dart
import 'dart:ui';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/account_deletion.dart';
import 'package:disalive/domain/my_router.dart';
import 'package:disalive/domain/services/push_notification_service.dart';
import 'package:disalive/presentation/bloc/auth/auth_bloc.dart';
import 'package:disalive/presentation/features/register/register_screen.dart';
import 'package:disalive/presentation/features/reset/reset_password_screen.dart';
import 'package:disalive/presentation/features/verify/totp_verification_screen.dart';
import 'package:disalive/presentation/widgets/modals/confirmation_modal.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class LoginScreen extends StatefulWidget {
  final String? notice;

  const LoginScreen({super.key, this.notice});

  @override
  State<LoginScreen> createState() => _LoginScreenState();

  static void routeToMe(BuildContext context, {String? notice}) {
    Navigator.of(context).pushNamedAndRemoveUntil(
      MyRouter.login,
      (route) => false,
      arguments: notice,
    );
  }
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;

  String? _currentFcmToken;
  bool _pendingDialogOpen = false;
  bool _noticeShown = false;

  String? _resolveNotice(BuildContext context) {
    final arg = ModalRoute.of(context)?.settings.arguments;
    if (arg is String && arg.trim().isNotEmpty) return arg.trim();
    final direct = widget.notice?.trim();
    return (direct != null && direct.isNotEmpty) ? direct : null;
  }

  Future<void> _showPendingDeletionDialog(AuthPendingDeletion state) async {
    if (_pendingDialogOpen || !mounted) return;
    _pendingDialogOpen = true;
    final scheduledText = state.deletionScheduledAt != null
        ? 'Окончательное удаление запланировано на ${formatUtcToLocalRussian(state.deletionScheduledAt!)}.'
        : 'Аккаунт находится в 7-дневном периоде ожидания удаления.';
    final description = state.requireTotp
        ? '$scheduledText\n\nЧтобы отменить удаление и войти, потребуется подтвердить вход кодом 2FA.'
        : '$scheduledText\n\nВы можете отменить удаление и сразу вернуться в аккаунт.';

    final confirm = await showConfirmationDialog(
      context,
      title: 'Аккаунт запланирован к удалению',
      description: description,
      confirmText: state.requireTotp
          ? 'Ввести код 2FA'
          : 'Восстановить и войти',
      cancelText: 'Отмена',
      icon: CupertinoIcons.arrow_counterclockwise_circle_fill,
    );
    _pendingDialogOpen = false;
    if (confirm != true || !mounted) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (state.requireTotp) {
      Navigator.of(context).push(
        CupertinoPageRoute(
          builder: (context) => TotpVerificationScreen(
            email: email,
            password: password,
            fcmToken: _currentFcmToken,
            restorePendingDeletion: true,
            deletionScheduledAt: state.deletionScheduledAt,
          ),
        ),
      );
    } else {
      context.read<AuthBloc>().add(
        CancelAccountDeletionPressed(
          email: email,
          password: password,
          fcmToken: _currentFcmToken,
        ),
      );
    }
  }

  bool get _credentialsValid {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    return email.isNotEmpty && email.contains('@') && password.length >= 6;
  }

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_onCredentialsChanged);
    _passwordController.addListener(_onCredentialsChanged);
    _emailFocus.addListener(() => setState(() {}));
    _passwordFocus.addListener(() => setState(() {}));
  }

  void _onCredentialsChanged() => setState(() {});

  @override
  void dispose() {
    _emailController.removeListener(_onCredentialsChanged);
    _passwordController.removeListener(_onCredentialsChanged);
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty) {
      CustomToast.open(context: context, message: 'Введите email');
      return;
    }

    if (!email.contains('@')) {
      CustomToast.open(context: context, message: 'Введите корректный email');
      return;
    }

    if (password.length < 6) {
      CustomToast.open(
        context: context,
        message: 'Пароль должен содержать не менее 6 символов',
      );
      return;
    }

    _currentFcmToken = await PushNotificationService.getToken();
    if (!mounted) return;

    context.read<AuthBloc>().add(
      LoginButtonPressed(
        email: email,
        password: password,
        fcmToken: _currentFcmToken,
      ),
    );
  }

  Widget _buildInputLabel(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 4),
        child: Text(
          text.toUpperCase(),
          style: AppText.lowTextStyle.copyWith(
            // 🎯 Динамический цвет для второстепенного текста
            color: AppColors.greyple,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }

  BoxDecoration _glassInputDecoration(bool hasFocus) {
    return BoxDecoration(
      // 🎯 AppColors.actionGrey уже динамический (тёмно-серый / светло-серый)
      color: AppColors.actionGrey,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        // 🎯 Динамическая рамка: blurple при фокусе, divider в покое
        color: hasFocus ? AppColors.blurple : AppColors.divider,
        width: hasFocus ? 1.5 : 1.0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDarkMode();
    final notice = _resolveNotice(context);
    if (notice != null && !_noticeShown) {
      _noticeShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.info_circle_fill,
          color: AppColors.blurple,
          message: notice,
        );
      });
    }

    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthFailure) {
          CustomToast.open(context: context, message: state.error);
        } else if (state is AuthPendingDeletion) {
          _showPendingDeletionDialog(state);
        } else if (state is AuthTotpRequired) {
          final email = _emailController.text.trim();
          final password = _passwordController.text.trim();

          Navigator.of(context).push(
            CupertinoPageRoute(
              builder: (context) => TotpVerificationScreen(
                email: email,
                password: password,
                fcmToken: _currentFcmToken,
              ),
            ),
          );
        } else if (state is AuthAuthenticated) {
          if (state.restored) {
            CustomToast.open(
              context: context,
              icon: CupertinoIcons.checkmark_alt_circle_fill,
              color: AppColors.green,
              message: state.message ?? 'Аккаунт успешно восстановлен!',
            );
          }
          Navigator.of(
            context,
          ).pushNamedAndRemoveUntil(MyRouter.home, (route) => false);
        }
      },
      builder: (context, state) {
        return CupertinoPageScaffold(
          backgroundColor: AppColors.mainBackground,
          child: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: Stack(
              children: [
                // 🎯 Фоновые пятна (чуть приглушены для светлой темы)
                Positioned(
                  top: MediaQuery.of(context).size.height * 0.1,
                  left: -100,
                  child: Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.blurple.withOpacity(
                        isDark ? 0.45 : 0.25,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.blurple.withOpacity(
                            isDark ? 0.45 : 0.25,
                          ),
                          blurRadius: 100,
                          spreadRadius: 50,
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: MediaQuery.of(context).size.height * 0.15,
                  right: -100,
                  child: Container(
                    width: 250,
                    height: 250,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.linkBlue.withOpacity(
                        isDark ? 0.35 : 0.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.linkBlue.withOpacity(
                            isDark ? 0.35 : 0.2,
                          ),
                          blurRadius: 100,
                          spreadRadius: 50,
                        ),
                      ],
                    ),
                  ),
                ),

                // 🎯 Стеклянная панель с адаптивными цветами
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: Container(
                          width: double.infinity,
                          height: double.infinity,
                          decoration: BoxDecoration(
                            // 🎯 Адаптивный фон стекла: чёрный полупрозрачный или белый полупрозрачный
                            color: isDark
                                ? CupertinoColors.black.withOpacity(0.25)
                                : CupertinoColors.white.withOpacity(0.75),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              // 🎯 Адаптивная рамка стекла
                              color: isDark
                                  ? CupertinoColors.white.withOpacity(0.15)
                                  : CupertinoColors.black.withOpacity(0.1),
                              width: 1.5,
                            ),
                            // 🎯 Тень только для светлой темы, чтобы панель "парила"
                            boxShadow: isDark
                                ? null
                                : [
                                    BoxShadow(
                                      color: CupertinoColors.black.withOpacity(
                                        0.05,
                                      ),
                                      blurRadius: 20,
                                      spreadRadius: 5,
                                    ),
                                  ],
                          ),
                          child: Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 32,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    'С возвращением!',
                                    style: AppText.highTextStyle.copyWith(
                                      // 🎯 AppColors.white динамический (белый в тёмной, почти чёрный в светлой)
                                      color: AppColors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Мы так рады видеть вас снова!',
                                    style: AppText.mediumTextStyle.copyWith(
                                      color: AppColors.greyple,
                                      fontSize: 15,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 40),

                                  SizedBox(
                                    width: double.infinity,
                                    child: Column(
                                      children: [
                                        _buildInputLabel('Email'),
                                        CupertinoTextField(
                                          controller: _emailController,
                                          focusNode: _emailFocus,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          autocorrect: false,
                                          style: AppText.mediumTextStyle
                                              .copyWith(
                                                color: AppColors
                                                    .white, // 🎯 Динамический
                                              ),
                                          cursorColor: AppColors.blurple,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 16,
                                          ),
                                          decoration: _glassInputDecoration(
                                            _emailFocus.hasFocus,
                                          ),
                                        ),
                                        const SizedBox(height: 20),

                                        _buildInputLabel('Пароль'),
                                        CupertinoTextField(
                                          controller: _passwordController,
                                          focusNode: _passwordFocus,
                                          obscureText: _obscurePassword,
                                          style: AppText.mediumTextStyle
                                              .copyWith(
                                                color: AppColors
                                                    .white, // 🎯 Динамический
                                              ),
                                          cursorColor: AppColors.blurple,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 16,
                                          ),
                                          decoration: _glassInputDecoration(
                                            _passwordFocus.hasFocus,
                                          ),
                                          suffix: CupertinoButton(
                                            padding: const EdgeInsets.only(
                                              right: 12,
                                            ),
                                            minSize: 0,
                                            onPressed: () {
                                              setState(() {
                                                _obscurePassword =
                                                    !_obscurePassword;
                                              });
                                            },
                                            child: Icon(
                                              _obscurePassword
                                                  ? CupertinoIcons.eye_fill
                                                  : CupertinoIcons
                                                        .eye_slash_fill,
                                              size: 20,
                                              // 🎯 Динамическая иконка
                                              color: AppColors.greyple,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),

                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: CupertinoButton(
                                      padding: EdgeInsets.zero,
                                      minSize: 0,
                                      onPressed: () {
                                        ResetPasswordScreen.open(context);
                                      },
                                      child: Text(
                                        'Забыли пароль?',
                                        style: AppText.mediumTextStyle.copyWith(
                                          color: AppColors.linkBlue,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 32),

                                  SizedBox(
                                    width: double.infinity,
                                    child: CupertinoButton.filled(
                                      onPressed:
                                          state is AuthLoading ||
                                              state is AuthRestoringAccount ||
                                              !_credentialsValid
                                          ? null
                                          : _handleLogin,
                                      color: AppColors.blurple,
                                      disabledColor: AppColors.blurple
                                          .withOpacity(0.5),
                                      padding:
                                          AppWidgetStyles.primaryButtonPadding,
                                      borderRadius: BorderRadius.circular(12),
                                      child:
                                          state is AuthLoading ||
                                              state is AuthRestoringAccount
                                          ? const CupertinoActivityIndicator(
                                              color: CupertinoColors.white,
                                            )
                                          : Text(
                                              'Войти',
                                              style: AppText.highTextStyle
                                                  .copyWith(
                                                    color:
                                                        CupertinoColors.white,
                                                    fontSize: 16,
                                                  ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: 24),

                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Нужна учетная запись?',
                                        style: AppText.mediumTextStyle.copyWith(
                                          color: AppColors.greyple,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      CupertinoButton(
                                        padding: EdgeInsets.zero,
                                        onPressed: () {
                                          RegisterScreen.open(context);
                                        },
                                        minimumSize: Size(0, 0),
                                        child: Text(
                                          'Зарегистрироваться',
                                          style: AppText.mediumTextStyle
                                              .copyWith(
                                                color: AppColors.linkBlue,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
