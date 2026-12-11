import 'dart:async';
import 'dart:io';

import 'package:disalive/domain/models/app_update.dart';
import 'package:disalive/presentation/features/updates/app_update_download_controller.dart';
import 'package:disalive/presentation/features/updates/app_update_progress_overlay.dart';
import 'package:disalive/presentation/features/updates/app_update_sheet.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_file/open_file.dart';

void main() {
  const testUpdate = AppUpdate(
    isUpdateAvailable: true,
    version: '1.2.3',
    downloadUrl: 'https://disalive.ru/downloads/disalive-1.2.3.apk',
    changelog: 'Исправления и улучшения',
    sizeInBytes: 1024,
    about: 'Описание релиза',
  );

  testWidgets(
    'shows progress overlay when AppUpdateSheet closes during download and hides after install',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('disalive_upd_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final apkFile = File('${tempDir.path}/disalive-1.2.3.apk')
        ..writeAsBytesSync([1, 2, 3, 4]);

      final downloadCompleter = Completer<File>();
      void Function(int, int)? emitProgress;

      final controller = AppUpdateDownloadController(
        canInstallPackages: () async => true,
        downloadFile: (uri, version, onProgress) {
          emitProgress = onProgress;
          return downloadCompleter.future;
        },
        openInstaller: (_) async => OpenResult(type: ResultType.done),
      );
      addTearDown(controller.dispose);

      final navKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        CupertinoApp(
          navigatorKey: navKey,
          builder: (context, child) => Stack(
            children: [
              ?child,
              AppUpdateProgressOverlay(
                controller: controller,
                onTapOpenSheet: (update) {
                  final ctx = navKey.currentContext;
                  if (ctx != null) {
                    unawaited(
                      showAppUpdateSheet(ctx, update, controller: controller),
                    );
                  }
                },
              ),
            ],
          ),
          home: Builder(
            builder: (context) => CupertinoPageScaffold(
              child: Center(
                child: CupertinoButton(
                  onPressed: () => showAppUpdateSheet(
                    context,
                    testUpdate,
                    controller: controller,
                  ),
                  child: const Text('Open update'),
                ),
              ),
            ),
          ),
        ),
      );

      // Open sheet
      await tester.tap(find.text('Open update'));
      await tester.pumpAndSettle();
      expect(find.text('Доступно обновление 1.2.3'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('app_update_progress_overlay')),
        findsNothing,
      );

      // Start download
      await tester.tap(find.text('Скачать и установить'));
      await tester.pump();

      emitProgress?.call(45, 100);
      await tester.pump();
      expect(find.text('Загрузка 45%'), findsOneWidget);
      // Overlay stays hidden while sheet is open
      expect(
        find.byKey(const ValueKey('app_update_progress_overlay')),
        findsNothing,
      );

      // Minimize sheet -> overlay appears with current percentage
      await tester.tap(find.text('Свернуть'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('app_update_progress_overlay')),
        findsOneWidget,
      );
      expect(find.text('Загрузка обновления 1.2.3 · 45%'), findsOneWidget);

      // Progress continues updating in background
      emitProgress?.call(82, 100);
      await tester.pump();
      expect(find.text('Загрузка обновления 1.2.3 · 82%'), findsOneWidget);

      // Complete download & open installer -> overlay hides
      downloadCompleter.complete(apkFile);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('app_update_progress_overlay')),
        findsNothing,
      );
    },
  );

  testWidgets('overlay shows error when background download fails and can be dismissed', (
    tester,
  ) async {
    final downloadCompleter = Completer<File>();
    final controller = AppUpdateDownloadController(
      canInstallPackages: () async => true,
      downloadFile: (uri, version, onProgress) => downloadCompleter.future,
      openInstaller: (_) async => OpenResult(type: ResultType.done),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(
        builder: (context, child) => Stack(
          children: [
            ?child,
            AppUpdateProgressOverlay(
              controller: controller,
              onTapOpenSheet: (_) {},
            ),
          ],
        ),
        home: const CupertinoPageScaffold(child: SizedBox.shrink()),
      ),
    );

    unawaited(controller.startDownloadAndInstall(testUpdate));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('app_update_progress_overlay')),
      findsOneWidget,
    );

    downloadCompleter.completeError(Exception('network error'));
    await tester.pumpAndSettle();

    expect(find.text('Ошибка загрузки обновления'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('app_update_overlay_dismiss_btn')),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('app_update_progress_overlay')),
      findsNothing,
    );
  });
}
