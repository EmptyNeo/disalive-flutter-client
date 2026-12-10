import 'package:record/record.dart';

/// Preferred web recording encoders in priority order.
///
/// `aacLc` produces `audio/mp4` (`.m4a`) where supported (Safari, modern
/// Chrome/Edge), which matches native recordings and plays everywhere.
/// `opus` falls back to WebM/Opus (saved as `.weba` so the backend and client
/// classify it as audio rather than video), and `wav` is the universal
/// software-encoded fallback.
const List<AudioEncoder> webVoiceEncoderPriority = [
  AudioEncoder.aacLc,
  AudioEncoder.opus,
  AudioEncoder.wav,
];

/// Normalized file extension and audio MIME type for a web voice recording.
typedef WebVoiceRecordingFormat = ({String extension, String mimeType});

/// Resolves a browser recording's [rawMimeType] into an extension supported as
/// audio by both the backend (`m4a`, `mp3`, `wav`, `ogg`, `weba`, `aac`,
/// `opus`, `flac`) and [FileType.fromExtension], along with a clean `audio/*`
/// MIME type.
WebVoiceRecordingFormat resolveWebVoiceRecordingFormat(
  String rawMimeType, {
  AudioEncoder? fallbackEncoder,
}) {
  final baseMime = rawMimeType.split(';').first.trim().toLowerCase();

  switch (baseMime) {
    case 'audio/mp4':
    case 'audio/x-m4a':
    case 'audio/m4a':
    case 'video/mp4':
      return (extension: 'm4a', mimeType: 'audio/mp4');
    case 'audio/aac':
    case 'audio/x-aac':
      return (extension: 'aac', mimeType: 'audio/aac');
    case 'audio/webm':
    case 'video/webm':
      return (extension: 'weba', mimeType: 'audio/webm');
    case 'audio/ogg':
    case 'application/ogg':
    case 'video/ogg':
      return (extension: 'ogg', mimeType: 'audio/ogg');
    case 'audio/opus':
      return (extension: 'opus', mimeType: 'audio/opus');
    case 'audio/wav':
    case 'audio/x-wav':
    case 'audio/vnd.wave':
    case 'audio/wave':
      return (extension: 'wav', mimeType: 'audio/wav');
    case 'audio/flac':
    case 'audio/x-flac':
      return (extension: 'flac', mimeType: 'audio/flac');
    case 'audio/mpeg':
    case 'audio/mp3':
      return (extension: 'mp3', mimeType: 'audio/mpeg');
    case '':
    case 'application/octet-stream':
      return _formatForEncoder(fallbackEncoder, rawMimeType);
    default:
      throw UnsupportedError('Неподдерживаемый формат записи: $rawMimeType');
  }
}

WebVoiceRecordingFormat _formatForEncoder(
  AudioEncoder? encoder,
  String rawMimeType,
) {
  return switch (encoder) {
    AudioEncoder.aacLc ||
    AudioEncoder.aacEld ||
    AudioEncoder.aacHe => (extension: 'm4a', mimeType: 'audio/mp4'),
    AudioEncoder.opus => (extension: 'weba', mimeType: 'audio/webm'),
    AudioEncoder.wav => (extension: 'wav', mimeType: 'audio/wav'),
    AudioEncoder.flac => (extension: 'flac', mimeType: 'audio/flac'),
    _ => throw UnsupportedError('Неподдерживаемый формат записи: $rawMimeType'),
  };
}
