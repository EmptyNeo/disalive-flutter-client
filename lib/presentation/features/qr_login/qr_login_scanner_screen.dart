import 'dart:async';

import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/repositories/permission_repository.dart';
import 'package:disalive/presentation/features/qr_login/bloc/qr_login_bloc.dart';
import 'package:disalive/presentation/features/qr_login/qr_login_confirm_sheet.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/widgets/buttons/glass_icon_button.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class QrLoginScannerScreen extends StatefulWidget {
  const QrLoginScannerScreen({super.key, this.bloc});

  final QrLoginBloc? bloc;

  static Future<bool?> open(BuildContext context) {
    return SwipeToDismissRoute.push<bool>(
      context,
      (_) => const QrLoginScannerScreen(),
    );
  }

  @override
  State<QrLoginScannerScreen> createState() => _QrLoginScannerScreenState();
}

class _QrLoginScannerScreenState extends State<QrLoginScannerScreen>
    with WidgetsBindingObserver {
  late final QrLoginBloc _bloc;
  late final bool _ownsBloc;
  late final MobileScannerController _scannerController;

  bool _checkingPermission = true;
  bool _hasPermission = false;
  bool _torchEnabled = false;
  bool _isConfirmSheetOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.bloc != null) {
      _bloc = widget.bloc!;
      _ownsBloc = false;
    } else {
      _bloc = sl<QrLoginBloc>();
      _ownsBloc = true;
    }
    _scannerController = MobileScannerController(
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.normal,
      autoStart: true,
    );
    unawaited(_ensureCameraPermission());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_hasPermission) {
      unawaited(_ensureCameraPermission(requestIfDenied: false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scannerController.dispose();
    if (_ownsBloc) {
      _bloc.close();
    }
    super.dispose();
  }

  Future<void> _ensureCameraPermission({bool requestIfDenied = true}) async {
    final permissionRepo = sl<PermissionRepository>();
    var granted = await permissionRepo.hasCameraPermission();
    if (!granted && requestIfDenied) {
      granted = await permissionRepo.requestCameraPermission();
    }
    if (!mounted) return;
    setState(() {
      _hasPermission = granted;
      _checkingPermission = false;
    });
  }

  void _onDetect(BarcodeCapture capture) {
    if (_bloc.state.status != QrLoginStatus.scanning) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        unawaited(_scannerController.stop());
        _bloc.add(QrCodeDetected(raw));
        return;
      }
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _scannerController.toggleTorch();
      if (!mounted) return;
      setState(() => _torchEnabled = !_torchEnabled);
    } catch (_) {
      if (!mounted) return;
      CustomToast.open(
        context: context,
        message: 'Фонарик недоступен на этом устройстве',
      );
    }
  }

  Future<void> _resumeScanning() async {
    _bloc.add(const ResetQrScanner());
    if (_hasPermission) {
      try {
        await _scannerController.start();
      } catch (_) {}
    }
  }

  Future<void> _openConfirmSheet(QrLoginState state) async {
    final scanResult = state.scanResult;
    if (scanResult == null || _isConfirmSheetOpen || !mounted) return;
    _isConfirmSheetOpen = true;
    final confirmed = await QrLoginConfirmSheet.show(
      context,
      bloc: _bloc,
      scanResult: scanResult,
    );
    _isConfirmSheetOpen = false;
    if (!mounted) return;

    if (confirmed == true) {
      CustomToast.open(
        context: context,
        icon: CupertinoIcons.checkmark_alt_circle_fill,
        color: AppColors.green,
        message: 'Вход выполнен',
      );
      Navigator.of(context).pop(true);
    } else if (_bloc.state.status != QrLoginStatus.failure) {
      await _resumeScanning();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<QrLoginBloc, QrLoginState>(
      bloc: _bloc,
      listener: (context, state) {
        if (state.status == QrLoginStatus.awaitingConfirmation &&
            state.scanResult != null) {
          unawaited(_openConfirmSheet(state));
        } else if (state.status == QrLoginStatus.failure &&
            state.errorMessage != null &&
            !_isConfirmSheetOpen) {
          CustomToast.open(
            context: context,
            message: state.errorMessage!,
          );
        }
      },
      builder: (context, state) {
        return CupertinoPageScaffold(
          backgroundColor: CupertinoColors.transparent,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: AppColors.mainBackground,
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.12),
                    width: 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: _checkingPermission
                            ? const Center(
                                child: CupertinoActivityIndicator(radius: 13),
                              )
                            : _hasPermission
                            ? _buildCameraBody(state)
                            : _buildPermissionDenied(),
                      ),
                      const CustomBackButton(positioned: 10),
                      if (_hasPermission && !_checkingPermission)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: GlassIconButton(
                            icon: _torchEnabled
                                ? CupertinoIcons.bolt_fill
                                : CupertinoIcons.bolt_slash,
                            onTap: _toggleTorch,
                            size: 36,
                          ),
                        ),
                      Positioned(
                        top: 16,
                        left: 56,
                        right: 56,
                        child: IgnorePointer(
                          child: Text(
                            'Сканировать QR-код',
                            textAlign: TextAlign.center,
                            style: AppText.highTextStyle.copyWith(
                              color: CupertinoColors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              shadows: [
                                Shadow(
                                  color: CupertinoColors.black.withValues(
                                    alpha: 0.65,
                                  ),
                                  blurRadius: 8,
                                ),
                              ],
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
    );
  }

  Widget _buildCameraBody(QrLoginState state) {
    final showRetryCard =
        state.status == QrLoginStatus.invalidQr ||
        (state.status == QrLoginStatus.failure && !_isConfirmSheetOpen);

    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _scannerController,
          onDetect: _onDetect,
          errorBuilder: (context, error) => _buildCameraError(error),
        ),
        IgnorePointer(
          child: CustomPaint(
            painter: _QrViewfinderPainter(
              frameColor: state.status == QrLoginStatus.invalidQr
                  ? AppColors.errorRed
                  : AppColors.blurple,
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 32,
          child: showRetryCard
              ? _buildRetryCard(
                  state.errorMessage ?? 'Не удалось распознать QR-код',
                )
              : Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: CupertinoColors.black.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: CupertinoColors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: const Text(
                    'Наведите камеру на QR-код на экране входа Disalive',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: CupertinoColors.white,
                      fontSize: 13.5,
                      height: 1.35,
                    ),
                  ),
                ),
        ),
        if (state.status == QrLoginStatus.loadingScan)
          Container(
            color: CupertinoColors.black.withValues(alpha: 0.55),
            alignment: Alignment.center,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.white.withValues(alpha: 0.12),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CupertinoActivityIndicator(radius: 13),
                  const SizedBox(height: 12),
                  Text(
                    'Проверка QR-кода…',
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRetryCard(String message) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightGrey.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.errorRed.withValues(alpha: 0.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                CupertinoIcons.exclamationmark_circle_fill,
                color: AppColors.errorRed,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.white,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _resumeScanning,
            child: Container(
              height: 42,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.blurple,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                'Сканировать снова',
                style: AppText.mediumTextStyle.copyWith(
                  color: AppColors.onBlurple,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionDenied() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.actionGrey,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                CupertinoIcons.camera,
                size: 32,
                color: AppColors.iconGrey,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Нет доступа к камере',
              textAlign: TextAlign.center,
              style: AppText.highTextStyle.copyWith(
                color: AppColors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Разрешите приложению Disalive использовать камеру в настройках устройства, чтобы сканировать QR-коды для входа.',
              textAlign: TextAlign.center,
              style: AppText.mediumTextStyle.copyWith(
                color: AppColors.greyple,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () => sl<PermissionRepository>().openDeviceSettings(),
              child: Container(
                height: 46,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.blurple,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Открыть настройки',
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.onBlurple,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            CupertinoButton(
              onPressed: _ensureCameraPermission,
              child: Text(
                'Проверить снова',
                style: AppText.mediumTextStyle.copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraError(MobileScannerException error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          error.errorDetails?.message ?? 'Не удалось запустить камеру',
          textAlign: TextAlign.center,
          style: AppText.mediumTextStyle.copyWith(color: AppColors.greyple),
        ),
      ),
    );
  }
}

class _QrViewfinderPainter extends CustomPainter {
  const _QrViewfinderPainter({required this.frameColor});

  final Color frameColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cutoutSize = (size.shortestSide * 0.68).clamp(200.0, 280.0);
    final cutoutRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.46),
      width: cutoutSize,
      height: cutoutSize,
    );
    const radius = Radius.circular(22);
    final cutoutRRect = RRect.fromRectAndRadius(cutoutRect, radius);

    final overlayPath = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(cutoutRRect)
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      overlayPath,
      Paint()..color = CupertinoColors.black.withValues(alpha: 0.58),
    );

    final borderPaint = Paint()
      ..color = CupertinoColors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(cutoutRRect, borderPaint);

    // Accent corner brackets
    final cornerPaint = Paint()
      ..color = frameColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    const cornerLen = 28.0;
    const r = 22.0;
    final l = cutoutRect.left;
    final t = cutoutRect.top;
    final ri = cutoutRect.right;
    final b = cutoutRect.bottom;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(l, t + cornerLen)
        ..lineTo(l, t + r)
        ..arcToPoint(Offset(l + r, t), radius: const Radius.circular(r))
        ..lineTo(l + cornerLen, t),
      cornerPaint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(ri - cornerLen, t)
        ..lineTo(ri - r, t)
        ..arcToPoint(Offset(ri, t + r), radius: const Radius.circular(r))
        ..lineTo(ri, t + cornerLen),
      cornerPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(ri, b - cornerLen)
        ..lineTo(ri, b - r)
        ..arcToPoint(Offset(ri - r, b), radius: const Radius.circular(r))
        ..lineTo(ri - cornerLen, b),
      cornerPaint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(l + cornerLen, b)
        ..lineTo(l + r, b)
        ..arcToPoint(Offset(l, b - r), radius: const Radius.circular(r))
        ..lineTo(l, b - cornerLen),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _QrViewfinderPainter oldDelegate) =>
      oldDelegate.frameColor != frameColor;
}
