import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/app_update.dart';
import 'package:disalive/presentation/features/updates/app_update_download_controller.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show LinearProgressIndicator;

/// Компактный плавающий оверлей с прогрессом фоновой загрузки обновления,
/// запущенного через `AppUpdateSheet`.
class AppUpdateProgressOverlay extends StatelessWidget {
  const AppUpdateProgressOverlay({
    super.key,
    required this.onTapOpenSheet,
    this.controller,
  });

  final void Function(AppUpdate update) onTapOpenSheet;
  final AppUpdateDownloadController? controller;

  @override
  Widget build(BuildContext context) {
    final ctrl = controller ?? AppUpdateDownloadController.instance;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        if (!ctrl.shouldShowOverlay) {
          return const SizedBox.shrink();
        }

        final update = ctrl.activeUpdate!;
        final percent = ctrl.percent;
        final hasError = ctrl.error != null && !ctrl.isBusy;

        final String title;
        if (hasError) {
          title = 'Ошибка загрузки обновления';
        } else if (ctrl.isInstalling) {
          title = 'Открытие установщика ${update.version}...';
        } else if (percent != null) {
          title = 'Загрузка обновления ${update.version} · $percent%';
        } else {
          title = 'Загрузка обновления ${update.version}...';
        }

        return SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: GestureDetector(
                onTap: () => onTapOpenSheet(update),
                child: Container(
                  key: const ValueKey('app_update_progress_overlay'),
                  constraints: const BoxConstraints(maxWidth: 420),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.darkGrey.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: hasError
                          ? AppColors.errorRed.withValues(alpha: 0.5)
                          : AppColors.white.withValues(alpha: 0.14),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          if (hasError)
                            Icon(
                              CupertinoIcons.exclamationmark_circle_fill,
                              color: AppColors.errorRed,
                              size: 18,
                            )
                          else
                            Icon(
                              CupertinoIcons.arrow_down_circle_fill,
                              color: AppColors.blurple,
                              size: 18,
                            ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                          if (hasError) ...[
                            const SizedBox(width: 8),
                            GestureDetector(
                              key: const ValueKey(
                                'app_update_overlay_dismiss_btn',
                              ),
                              behavior: HitTestBehavior.opaque,
                              onTap: ctrl.dismissOverlay,
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(
                                  CupertinoIcons.xmark,
                                  color: AppColors.greyple,
                                  size: 16,
                                ),
                              ),
                            ),
                          ] else if (percent == null) ...[
                            const SizedBox(width: 8),
                            const CupertinoActivityIndicator(radius: 8),
                          ],
                        ],
                      ),
                      if (!hasError) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            minHeight: 4,
                            value: ctrl.progress,
                            color: AppColors.blurple,
                            backgroundColor: AppColors.divider,
                          ),
                        ),
                      ],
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
}
