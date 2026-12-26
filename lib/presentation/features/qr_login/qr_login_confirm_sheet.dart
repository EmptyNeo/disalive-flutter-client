import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/qr_login.dart';
import 'package:disalive/presentation/features/qr_login/bloc/qr_login_bloc.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class QrLoginConfirmSheet extends StatefulWidget {
  const QrLoginConfirmSheet({
    super.key,
    required this.bloc,
    required this.scanResult,
  });

  final QrLoginBloc bloc;
  final QrLoginScanResult scanResult;

  static Future<bool?> show(
    BuildContext context, {
    required QrLoginBloc bloc,
    required QrLoginScanResult scanResult,
  }) {
    return showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Подтверждение входа по QR',
      barrierColor: CupertinoColors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, _, _) => Align(
        alignment: Alignment.bottomCenter,
        child: BlocProvider.value(
          value: bloc,
          child: QrLoginConfirmSheet(
            bloc: bloc,
            scanResult: scanResult,
          ),
        ),
      ),
      transitionBuilder: (context, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
    );
  }

  @override
  State<QrLoginConfirmSheet> createState() => _QrLoginConfirmSheetState();
}

class _QrLoginConfirmSheetState extends State<QrLoginConfirmSheet> {
  bool _resolved = false;

  IconData _deviceIcon(String? deviceType) {
    switch (deviceType?.toLowerCase()) {
      case 'mobile':
      case 'phone':
        return CupertinoIcons.device_phone_portrait;
      case 'tablet':
        return CupertinoIcons.device_laptop;
      default:
        return CupertinoIcons.desktopcomputer;
    }
  }

  @override
  void dispose() {
    if (!_resolved &&
        widget.bloc.state.status == QrLoginStatus.awaitingConfirmation) {
      widget.bloc.add(const CancelQrLogin(silent: true));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final device = widget.scanResult.device;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop &&
            !_resolved &&
            widget.bloc.state.status == QrLoginStatus.awaitingConfirmation) {
          _resolved = true;
          widget.bloc.add(const CancelQrLogin(silent: true));
        }
      },
      child: BlocConsumer<QrLoginBloc, QrLoginState>(
        bloc: widget.bloc,
        listener: (context, state) {
          if (state.status == QrLoginStatus.confirmed) {
            _resolved = true;
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop(true);
            }
          } else if (state.status == QrLoginStatus.cancelled) {
            _resolved = true;
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop(false);
            }
          } else if (state.status == QrLoginStatus.failure) {
            _resolved = true;
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop(false);
            }
          }
        },
        builder: (context, state) {
          final isConfirming = state.status == QrLoginStatus.confirming;
          final isCancelling = state.status == QrLoginStatus.cancelling;
          final isBusy = isConfirming || isCancelling;

          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.glassPanelTop,
                      AppColors.glassPanelBottom,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: AppColors.divider.withValues(alpha: 0.7),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: CupertinoColors.black.withValues(alpha: 0.35),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 5,
                          decoration: BoxDecoration(
                            color: AppColors.greyple.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppColors.blurple.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            _deviceIcon(device.deviceType),
                            size: 28,
                            color: AppColors.blurple,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Вход в Disalive',
                          textAlign: TextAlign.center,
                          style: AppText.highTextStyle.copyWith(
                            color: AppColors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Никогда не сканируйте QR-коды от незнакомцев. Вы действительно хотите войти на этом устройстве?',
                          textAlign: TextAlign.center,
                          style: AppText.mediumTextStyle.copyWith(
                            color: AppColors.greyple,
                            fontSize: 13.5,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.actionGrey,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.divider.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Column(
                            children: [
                              _DeviceInfoRow(
                                icon: _deviceIcon(device.deviceType),
                                label: 'Устройство',
                                value: device.effectiveLabel,
                              ),
                              if (device.ip != null &&
                                  device.ip!.trim().isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  child: Container(
                                    height: 1,
                                    color: AppColors.divider.withValues(
                                      alpha: 0.55,
                                    ),
                                  ),
                                ),
                                _DeviceInfoRow(
                                  icon: CupertinoIcons.globe,
                                  label: 'IP-адрес',
                                  value: device.ip!.trim(),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        GestureDetector(
                          key: const ValueKey('qr_login_confirm_button'),
                          onTap: isBusy
                              ? null
                              : () => widget.bloc.add(const ConfirmQrLogin()),
                          child: Container(
                            height: 48,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: isBusy
                                  ? AppColors.blurple.withValues(alpha: 0.6)
                                  : AppColors.blurple,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            alignment: Alignment.center,
                            child: isConfirming
                                ? const CupertinoActivityIndicator(
                                    color: CupertinoColors.white,
                                  )
                                : Text(
                                    'Да, войти',
                                    style: AppText.mediumTextStyle.copyWith(
                                      color: AppColors.onBlurple,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          key: const ValueKey('qr_login_cancel_button'),
                          onTap: isBusy
                              ? null
                              : () {
                                  _resolved = true;
                                  widget.bloc.add(const CancelQrLogin());
                                },
                          child: Container(
                            height: 46,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: AppColors.actionGrey,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.divider.withValues(alpha: 0.7),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: isCancelling
                                ? const CupertinoActivityIndicator()
                                : Text(
                                    'Отмена',
                                    style: AppText.mediumTextStyle.copyWith(
                                      color: AppColors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DeviceInfoRow extends StatelessWidget {
  const _DeviceInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.lightGrey,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 17, color: AppColors.accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppText.lowTextStyle.copyWith(
                  color: AppColors.greyple,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.mediumTextStyle.copyWith(
                  color: AppColors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
