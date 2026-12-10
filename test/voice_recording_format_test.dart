import 'package:disalive/domain/enums/file_type.dart';
import 'package:disalive/presentation/features/chat/widgets/voice/voice_recording_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

void main() {
  const backendAudioExtensions = {
    'm4a',
    'mp3',
    'wav',
    'ogg',
    'weba',
    'aac',
    'opus',
    'flac',
  };

  group('webVoiceEncoderPriority', () {
    test('prefers aacLc (m4a) before opus and wav', () {
      expect(webVoiceEncoderPriority, [
        AudioEncoder.aacLc,
        AudioEncoder.opus,
        AudioEncoder.wav,
      ]);
    });
  });

  group('resolveWebVoiceRecordingFormat', () {
    test('maps mp4/m4a audio and video-labeled mp4 to m4a', () {
      for (final raw in [
        'audio/mp4',
        'audio/mp4;codecs=mp4a.40.2',
        'audio/x-m4a',
        'audio/m4a',
        'video/mp4',
      ]) {
        final format = resolveWebVoiceRecordingFormat(raw);
        expect(format.extension, 'm4a', reason: raw);
        expect(format.mimeType, 'audio/mp4', reason: raw);
        expect(backendAudioExtensions, contains(format.extension));
        expect(FileType.fromExtension(format.extension), FileType.audio);
      }
    });

    test('maps webm recordings to weba so server and client treat as audio', () {
      for (final raw in [
        'audio/webm',
        'audio/webm;codecs=opus',
        'video/webm',
        'video/webm;codecs=opus',
      ]) {
        final format = resolveWebVoiceRecordingFormat(raw);
        expect(format.extension, 'weba', reason: raw);
        expect(format.mimeType, 'audio/webm', reason: raw);
        expect(backendAudioExtensions, contains(format.extension));
        expect(FileType.fromExtension(format.extension), FileType.audio);
      }
    });

    test('maps other supported browser audio MIME types to backend whitelist', () {
      final cases = <String, ({String ext, String mime})>{
        'audio/ogg;codecs=opus': (ext: 'ogg', mime: 'audio/ogg'),
        'application/ogg': (ext: 'ogg', mime: 'audio/ogg'),
        'video/ogg': (ext: 'ogg', mime: 'audio/ogg'),
        'audio/opus': (ext: 'opus', mime: 'audio/opus'),
        'audio/aac': (ext: 'aac', mime: 'audio/aac'),
        'audio/wav': (ext: 'wav', mime: 'audio/wav'),
        'audio/x-wav': (ext: 'wav', mime: 'audio/wav'),
        'audio/vnd.wave': (ext: 'wav', mime: 'audio/wav'),
        'audio/flac': (ext: 'flac', mime: 'audio/flac'),
        'audio/mpeg': (ext: 'mp3', mime: 'audio/mpeg'),
      };

      for (final entry in cases.entries) {
        final format = resolveWebVoiceRecordingFormat(entry.key);
        expect(format.extension, entry.value.ext, reason: entry.key);
        expect(format.mimeType, entry.value.mime, reason: entry.key);
        expect(backendAudioExtensions, contains(format.extension));
        expect(FileType.fromExtension(format.extension), FileType.audio);
      }
    });

    test('falls back to selected encoder when blob mime type is empty', () {
      expect(
        resolveWebVoiceRecordingFormat('', fallbackEncoder: AudioEncoder.aacLc),
        (extension: 'm4a', mimeType: 'audio/mp4'),
      );
      expect(
        resolveWebVoiceRecordingFormat(
          'application/octet-stream',
          fallbackEncoder: AudioEncoder.opus,
        ),
        (extension: 'weba', mimeType: 'audio/webm'),
      );
      expect(
        resolveWebVoiceRecordingFormat('', fallbackEncoder: AudioEncoder.wav),
        (extension: 'wav', mimeType: 'audio/wav'),
      );
    });

    test('throws UnsupportedError for unknown mime type', () {
      expect(
        () => resolveWebVoiceRecordingFormat('application/pdf'),
        throwsUnsupportedError,
      );
    });
  });
}
