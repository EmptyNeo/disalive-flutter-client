import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/account_deletion.dart';
import 'package:disalive/domain/repositories/account_deletion_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/presentation/bloc/session/session_bloc.dart';
import 'package:disalive/presentation/features/calls/bloc/call_bloc.dart';
import 'package:disalive/presentation/features/chat_server/bloc/chat_server_bloc.dart';
import 'package:disalive/presentation/features/home/home_screen.dart';
import 'package:disalive/presentation/features/login.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/buttons/glass_icon_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key, this.repository});

  final AccountDeletionRepository? repository;

  static Future<void> open(BuildContext context) {
    return SwipeToDismissRoute.push(
      context,
      (_) => const DeleteAccountScreen(),
    );
  }

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  late final AccountDeletionRepository _repository =
      widget.repository ?? sl<AccountDeletionRepository>();

  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();

  AccountDeletionStatus? _status;
  String? _verificationMethod;
  bool _loadingStatus = true;
  bool _submitting = false;
  bool _obscurePassword = true;
  int _step = 0; // 0: password, 1: 6-digit code
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loadingStatus = true;
      _error = null;
    });

    final result = await _repository.getStatus();
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _loadingStatus = false;
        _error = failure.message;
      }),
      (status) => setState(() {
        _loadingStatus = false;
        _status = status;
        _verificationMethod = status.verificationMethod;
      }),
    );
  }

  Future<void> _submitPassword() async {
    FocusScope.of(context).unfocus();
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _error = 'Введите текущий пароль');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final result = await _repository.sendDeleteCode(password: password);
    if (!mounted) return;

    result.fold(
      (failure) {
        if (failure is ConflictFailure &&
            failure.errors?['code'] == 'OWNS_SERVERS') {
          final rawServers = failure.errors?['servers'];
          final servers = rawServers is List
              ? rawServers
                    .whereType<Map>()
                    .map(
                      (s) => AccountDeletionOwnedServer.fromMap(
                        Map<String, dynamic>.from(s),
                      ),
                    )
                    .toList()
              : const <AccountDeletionOwnedServer>[];
          setState(() {
            _submitting = false;
            _error = failure.message;
            _status = AccountDeletionStatus(
              canDelete: false,
              ownedServers: servers,
              verificationMethod: _status?.verificationMethod ?? 'email',
              gracePeriodDays: _status?.gracePeriodDays ?? 7,
            );
          });
          return;
        }
        setState(() {
          _submitting = false;
          _error = failure.message;
        });
      },
      (method) {
        setState(() {
          _submitting = false;
          _verificationMethod = method;
          _codeController.clear();
          _step = 1;
        });
      },
    );
  }

  Future<void> _confirmDeletion() async {
    FocusScope.of(context).unfocus();
    final code = _codeController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = 'Введите 6-значный код подтверждения');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final result = await _repository.requestDeletion(
      password: _passwordController.text,
      inputCode: code,
    );
    if (!mounted) return;

    await result.fold<Future<void>>(
      (failure) async {
        setState(() {
          _submitting = false;
          _error = failure.message;
        });
      },
      (deletionResult) async {
        final days = deletionResult.gracePeriodDays;
        final scheduled = deletionResult.deletionScheduledAt != null
            ? ' (${formatUtcToLocalRussian(deletionResult.deletionScheduledAt!)})'
            : '';
        final notice =
            deletionResult.message ??
            'Удаление аккаунта запланировано на $days дней$scheduled. Вы можете восстановить его, войдя снова.';
        await _logoutAndGoToLogin(notice);
      },
    );
  }

  Future<void> _logoutAndGoToLogin(String notice) async {
    final scope = HomeScreen.scopeContext;
    if (scope != null && scope.mounted) {
      try {
        scope.read<ChatServerBloc>().add(
          DisconnectFromChatServer(clearCursor: true),
        );
      } catch (_) {}
      try {
        scope.read<CallBloc>().add(const LeaveCall());
      } catch (_) {}
      try {
        scope.read<SessionBloc>().add(LogoutLocally());
      } catch (_) {}
    }

    if (sl.isRegistered<SecureStorageService>()) {
      await sl<SecureStorageService>().clearAll();
    }
    if (sl.isRegistered<UserRepository>()) {
      sl<UserRepository>().clearCurrentUser();
    }

    if (!mounted) return;
    LoginScreen.routeToMe(context, notice: notice);
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.transparent,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.mainBackground,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.white.withValues(alpha: 0.12),
                  width: 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Row(
                        children: [
                          GlassIconButton(
                            icon: CupertinoIcons.back,
                            onTap: () {
                              if (_step == 1 && !_submitting) {
                                setState(() {
                                  _step = 0;
                                  _error = null;
                                });
                              } else {
                                Navigator.of(context).pop();
                              }
                            },
                            size: 36,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Удаление аккаунта',
                              style: AppText.highTextStyle.copyWith(
                                color: AppColors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      height: 1,
                      color: AppColors.white.withValues(alpha: 0.10),
                    ),
                    Expanded(
                      child: _buildBody(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loadingStatus) {
      return const Center(child: CupertinoActivityIndicator(radius: 13));
    }

    final status = _status;
    if (status == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error ?? 'Не удалось проверить статус учётной записи',
                textAlign: TextAlign.center,
                style: AppText.mediumTextStyle.copyWith(
                  color: AppColors.greyple,
                ),
              ),
              const SizedBox(height: 12),
              CupertinoButton(
                onPressed: _loadStatus,
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    }

    if (!status.canDelete) {
      return _buildOwnedServersBlocker(status);
    }

    return _step == 0 ? _buildPasswordStep(status) : _buildCodeStep();
  }

  Widget _buildOwnedServersBlocker(AccountDeletionStatus status) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.errorRed.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.errorRed.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                CupertinoIcons.exclamationmark_triangle_fill,
                color: AppColors.errorRed,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Вы владеете серверами',
                      style: AppText.mediumTextStyle.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Перед удалением аккаунта передайте права владельца другому участнику или удалите следующие серверы:',
                      style: AppText.lowTextStyle.copyWith(
                        color: AppColors.greyple,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final server in status.ownedServers) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.lightGrey,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                BuildAvatar(
                  url: server.pathAvatar,
                  wh: 40,
                  size: 18,
                  isGroup: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    server.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 12),
        CupertinoButton(
          onPressed: _loadStatus,
          child: const Text('Проверить снова'),
        ),
      ],
    );
  }

  Widget _buildPasswordStep(AccountDeletionStatus status) {
    final isTotp = (_verificationMethod ?? status.verificationMethod) == 'totp';
    final days = status.gracePeriodDays;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.errorRed.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.errorRed.withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    CupertinoIcons.trash_fill,
                    color: AppColors.errorRed,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Что произойдёт с аккаунтом',
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Все активные сессии будут завершены. В течение $days дней вы сможете восстановить аккаунт, просто войдя в него снова. После этого профиль будет безвозвратно анонимизирован как «Удалённый аккаунт».',
                style: AppText.lowTextStyle.copyWith(
                  color: AppColors.greyple,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'ТЕКУЩИЙ ПАРОЛЬ',
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 8),
        CupertinoTextField(
          key: const ValueKey('delete_account_password_field'),
          controller: _passwordController,
          obscureText: _obscurePassword,
          placeholder: 'Введите пароль',
          placeholderStyle: AppText.mediumTextStyle.copyWith(
            color: AppColors.greyple,
          ),
          style: AppText.mediumTextStyle.copyWith(color: AppColors.white),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider),
          ),
          suffix: CupertinoButton(
            padding: const EdgeInsets.only(right: 10),
            minimumSize: Size.zero,
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            child: Icon(
              _obscurePassword
                  ? CupertinoIcons.eye_fill
                  : CupertinoIcons.eye_slash_fill,
              size: 19,
              color: AppColors.greyple,
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.errorRed,
              fontSize: 13,
            ),
          ),
        ],
        const SizedBox(height: 20),
        GestureDetector(
          key: const ValueKey('delete_account_send_code_button'),
          onTap: _submitting ? null : _submitPassword,
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: _submitting
                  ? AppColors.errorRed.withValues(alpha: 0.6)
                  : AppColors.errorRed,
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: _submitting
                ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                : Text(
                    isTotp ? 'Ввести код 2FA' : 'Отправить код на почту',
                    style: AppText.mediumTextStyle.copyWith(
                      color: CupertinoColors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildCodeStep() {
    final isTotp = _verificationMethod == 'totp';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        Text(
          isTotp ? 'Код из приложения 2FA' : 'Код из письма',
          style: AppText.highTextStyle.copyWith(
            color: AppColors.white,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isTotp
              ? 'Введите 6-значный код из вашего приложения-аутентификатора для подтверждения удаления аккаунта.'
              : 'Мы отправили 6-значный код на вашу электронную почту. Введите его ниже для подтверждения удаления аккаунта.',
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 13.5,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 18),
        CupertinoTextField(
          key: const ValueKey('delete_account_code_field'),
          controller: _codeController,
          placeholder: '000000',
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          style: AppText.highTextStyle.copyWith(
            color: AppColors.white,
            fontSize: 22,
            letterSpacing: 6,
            fontWeight: FontWeight.w700,
          ),
          placeholderStyle: AppText.highTextStyle.copyWith(
            color: AppColors.greyple.withValues(alpha: 0.5),
            fontSize: 22,
            letterSpacing: 6,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.errorRed,
              fontSize: 13,
            ),
          ),
        ],
        const SizedBox(height: 20),
        GestureDetector(
          key: const ValueKey('delete_account_confirm_button'),
          onTap: _submitting ? null : _confirmDeletion,
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: _submitting
                  ? AppColors.errorRed.withValues(alpha: 0.6)
                  : AppColors.errorRed,
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: _submitting
                ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                : Text(
                    'Удалить аккаунт',
                    style: AppText.mediumTextStyle.copyWith(
                      color: CupertinoColors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        CupertinoButton(
          onPressed: _submitting
              ? null
              : () => setState(() {
                  _step = 0;
                  _error = null;
                }),
          child: Text(
            'Назад к паролю',
            style: AppText.mediumTextStyle.copyWith(color: AppColors.greyple),
          ),
        ),
      ],
    );
  }
}
