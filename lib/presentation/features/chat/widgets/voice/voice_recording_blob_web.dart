import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<({Uint8List bytes, String mimeType})> readRecordingBlob(
  String url,
) async {
  final response = await web.window.fetch(url.toJS).toDart;
  if (!response.ok) {
    throw StateError('Could not read the recorded audio blob.');
  }

  final blob = await response.blob().toDart;
  final jsBuffer = await blob.arrayBuffer().toDart;
  final buffer = jsBuffer.toDart;
  return (bytes: Uint8List.view(buffer), mimeType: blob.type);
}
