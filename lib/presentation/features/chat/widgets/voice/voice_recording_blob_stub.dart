import 'dart:typed_data';

Future<({Uint8List bytes, String mimeType})> readRecordingBlob(String url) {
  throw UnsupportedError('Browser recording blobs are only available on web.');
}
