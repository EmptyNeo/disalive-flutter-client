import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// A picked file that can be backed by a native path or browser bytes.
/// Native files stay on disk until upload, so large videos are not copied
/// into memory merely because they were selected.
class UploadFile {
  UploadFile.fromPath(
    String path, {
    String? name,
    this.mimeType,
    this.previewUrl,
  }) : _path = path,
       name = name ?? p.basename(path),
       bytes = null;

  UploadFile.fromBytes(
    Uint8List data, {
    required this.name,
    this.mimeType,
    this.previewUrl,
  }) : _path = null,
       bytes = data;

  final String name;
  final String? _path;
  final Uint8List? bytes;
  final String? mimeType;

  /// A browser-local URL used only to preview a freshly captured recording.
  final String? previewUrl;

  /// Kept for native draft paths and extension checks. Never use as a browser
  /// filesystem path; browser files have no accessible local path.
  String get path => _path ?? name;
  bool get hasNativePath => !kIsWeb && _path != null;

  Future<Uint8List> readAsBytes() async =>
      bytes ?? await File(_path!).readAsBytes();

  Future<int> length() async => bytes?.length ?? await File(_path!).length();

  bool existsSync() =>
      bytes != null || (hasNativePath && File(_path!).existsSync());
}
