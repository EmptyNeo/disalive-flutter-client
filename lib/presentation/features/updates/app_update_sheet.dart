import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/app_update.dart';
import 'package:disalive/presentation/features/updates/app_update_download_controller.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show LinearProgressIndicator;

Future<void> showAppUpdateSheet(
  BuildContext context,
  AppUpdate update, {
  AppUpdateDownloadController? controller,
}) async {
  final ctrl = controller ?? AppUpdateDownloadController.instance;
  if (ctrl.isSheetOpen) return;
  ctrl.setSheetOpen(true);
  try {
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (_) => _AppUpdateSheet(update: update, controller: ctrl),
    );
  } finally {
    ctrl.setSheetOpen(false);
  }
}

class _AppUpdateSheet extends StatefulWidget {
  const _AppUpdateSheet({
    required this.update,
    required this.controller,
  });

  final AppUpdate update;
  final AppUpdateDownloadController controller;

  @override
  State<_AppUpdateSheet> createState() => _AppUpdateSheetState();
}

class _AppUpdateSheetState extends State<_AppUpdateSheet> {
  Future<void> _install() async {
    final installed =
        await widget.controller.startDownloadAndInstall(widget.update);
    if (installed && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;

    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final isDownloading = ctrl.isDownloading;
        final isInstalling = ctrl.isInstalling;
        final isBusy = ctrl.isBusy;
        final progress = ctrl.progress;
        final percent = ctrl.percent;
        final error = ctrl.error;
        final needsInstallPermission = ctrl.needsInstallPermission;

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.75,
              ),
              decoration: BoxDecoration(
                color: AppColors.darkGrey,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.divider),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.greyple,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Доступно обновление ${widget.update.version}',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (widget.update.changelog.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        widget.update.changelog,
                        style: TextStyle(color: AppColors.white),
                      ),
                    ],
                    if (widget.update.about.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        widget.update.about.trim(),
                        style: TextStyle(color: AppColors.greyple, height: 1.4),
                      ),
                    ],
                    if (isDownloading || isInstalling) ...[
                      const SizedBox(height: 20),
                      if (progress == null && !isInstalling)
                        const CupertinoActivityIndicator()
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isInstalling
                                  ? 'Открытие установщика...'
                                  : 'Загрузка ${percent ?? 0}%',
                              style: TextStyle(color: AppColors.white),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: isInstalling ? 1.0 : progress,
                                color: AppColors.blurple,
                                backgroundColor: AppColors.divider,
                              ),
                            ),
                          ],
                        ),
                    ],
                    if (error != null) ...[
                      const SizedBox(height: 14),
                      Text(error, style: TextStyle(color: AppColors.errorRed)),
                    ],
                    if (needsInstallPermission) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Разрешите установку приложений из Disalive в настройках Android, затем вернитесь и нажмите «Скачать и установить».',
                        style: TextStyle(color: AppColors.greyple),
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: ctrl.openInstallSettings,
                        child: const Text('Открыть настройки'),
                      ),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoButton(
                        color: AppColors.blurple,
                        onPressed: isBusy ? null : _install,
                        child: Text(
                          'Скачать и установить',
                          style: TextStyle(
                            color: AppColors.onBlurple,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(isBusy ? 'Свернуть' : 'Позже'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
