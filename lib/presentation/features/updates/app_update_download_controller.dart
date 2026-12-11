import 'dart:io';

import 'package:dio/dio.dart';
import 'package:disalive/domain/models/app_update.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';

typedef CanInstallPackagesCheck = Future<bool> Function();
typedef OpenInstallSettingsAction = Future<void> Function();
typedef DownloadUpdateFileAction = Future<File> Function(
  Uri uri,
  String version,
  void Function(int received, int total) onProgress,
);
typedef OpenInstallerAction = Future<OpenResult> Function(String filePath);

/// Глобальный контроллер загрузки и установки обновления для [AppUpdateSheet].
/// Живёт вне жизненного цикла bottom sheet, чтобы загрузка продолжалась в фоне
/// после закрытия шторки и её прогресс мог отображаться в оверлее.
class AppUpdateDownloadController extends ChangeNotifier {
  AppUpdateDownloadController({
    CanInstallPackagesCheck? canInstallPackages,
    OpenInstallSettingsAction? openInstallSettings,
    DownloadUpdateFileAction? downloadFile,
    OpenInstallerAction? openInstaller,
  })  : _canInstallPackages = canInstallPackages ?? _defaultCanInstallPackages,
        _openInstallSettings =
            openInstallSettings ?? _defaultOpenInstallSettings,
        _downloadFile = downloadFile ?? _defaultDownloadFile,
        _openInstaller = openInstaller ?? _defaultOpenInstaller;

  static final AppUpdateDownloadController instance =
      AppUpdateDownloadController();

  static const _installChannel = MethodChannel('com.disalive/update');

  static Future<bool> _defaultCanInstallPackages() async =>
      await _installChannel.invokeMethod<bool>('canInstallPackages') ?? false;

  static Future<void> _defaultOpenInstallSettings() =>
      _installChannel.invokeMethod<void>('openInstallSettings');

  static Future<File> _defaultDownloadFile(
    Uri uri,
    String version,
    void Function(int received, int total) onProgress,
  ) async {
    final directory = await getTemporaryDirectory();
    final safeVersion = version.replaceAll(RegExp(r'[^0-9.]'), '');
    final file = File('${directory.path}/disalive-$safeVersion.apk');
    await Dio().download(
      uri.toString(),
      file.path,
      onReceiveProgress: onProgress,
    );
    return file;
  }

  static Future<OpenResult> _defaultOpenInstaller(String filePath) =>
      OpenFile.open(
        filePath,
        type: 'application/vnd.android.package-archive',
      );

  final CanInstallPackagesCheck _canInstallPackages;
  final OpenInstallSettingsAction _openInstallSettings;
  final DownloadUpdateFileAction _downloadFile;
  final OpenInstallerAction _openInstaller;

  AppUpdate? _activeUpdate;
  bool _isDownloading = false;
  bool _isInstalling = false;
  bool _isSheetOpen = false;
  bool _needsInstallPermission = false;
  String? _downloadedPath;
  String? _downloadedVersion;
  double? _progress;
  String? _error;

  AppUpdate? get activeUpdate => _activeUpdate;
  bool get isDownloading => _isDownloading;
  bool get isInstalling => _isInstalling;
  bool get isBusy => _isDownloading || _isInstalling;
  bool get isSheetOpen => _isSheetOpen;
  bool get needsInstallPermission => _needsInstallPermission;
  double? get progress => _progress;
  String? get error => _error;

  int? get percent =>
      _progress == null ? null : (_progress! * 100).clamp(0, 100).round();

  /// Оверлей показывается только когда шторка [AppUpdateSheet] закрыта,
  /// а загрузка/установка ещё идёт или завершилась ошибкой.
  bool get shouldShowOverlay =>
      !_isSheetOpen &&
      _activeUpdate != null &&
      (_isDownloading || _isInstalling || _error != null);

  void setSheetOpen(bool open) {
    if (_isSheetOpen == open) return;
    _isSheetOpen = open;
    notifyListeners();
  }

  Future<void> openInstallSettings() => _openInstallSettings();

  /// Возвращает `true`, если установщик успешно открыт.
  Future<bool> startDownloadAndInstall(AppUpdate update) async {
    if (isBusy) return false;

    final uri = Uri.tryParse(update.downloadUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      _activeUpdate = update;
      _error = 'Ссылка для загрузки недоступна.';
      notifyListeners();
      return false;
    }

    _activeUpdate = update;
    _isDownloading = true;
    _isInstalling = false;
    _needsInstallPermission = false;
    _progress = null;
    _error = null;
    notifyListeners();

    try {
      final canInstall = await _canInstallPackages();
      if (!canInstall) {
        _needsInstallPermission = true;
        _isDownloading = false;
        notifyListeners();
        return false;
      }

      final hasCachedFile =
          _downloadedPath != null &&
          _downloadedVersion == update.version &&
          await File(_downloadedPath!).exists();

      final File file;
      if (hasCachedFile) {
        _progress = 1.0;
        notifyListeners();
        file = File(_downloadedPath!);
      } else {
        file = await _downloadFile(uri, update.version, (received, total) {
          final next = total > 0 ? (received / total).clamp(0.0, 1.0) : null;
          if (next == _progress) return;
          // Не спамим перерисовками чаще чем на 1%
          if (next != null &&
              _progress != null &&
              (next - _progress!).abs() < 0.01 &&
              next < 1.0) {
            return;
          }
          _progress = next;
          notifyListeners();
        });
        _downloadedPath = file.path;
        _downloadedVersion = update.version;
      }

      if (await file.length() == 0) {
        throw const FileSystemException('Загруженный файл пуст.');
      }

      _isDownloading = false;
      _isInstalling = true;
      _progress = 1.0;
      notifyListeners();

      final result = await _openInstaller(file.path);
      if (result.type != ResultType.done) {
        throw StateError(result.message);
      }

      _isInstalling = false;
      _activeUpdate = null;
      _progress = null;
      _error = null;
      notifyListeners();
      return true;
    } catch (_) {
      _isDownloading = false;
      _isInstalling = false;
      _error =
          'Не удалось загрузить или открыть установщик. Попробуйте ещё раз.';
      notifyListeners();
      return false;
    }
  }

  void dismissOverlay() {
    if (isBusy) return;
    _error = null;
    _activeUpdate = null;
    _progress = null;
    notifyListeners();
  }
}
