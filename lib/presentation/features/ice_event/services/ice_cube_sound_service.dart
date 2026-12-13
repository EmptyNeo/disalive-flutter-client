import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Процедурный генератор и проигрыватель звуковых эффектов ивента «Ледяной куб»
/// (1-в-1 порт синтеза из веб-версии IceCubeAudio.js в PCM 16-bit mono WAV).
class IceCubeSoundService {
  IceCubeSoundService._();

  static final IceCubeSoundService instance = IceCubeSoundService._();

  static const String _mutedPrefsKey = 'ice_cube_sound_muted';
  static const int sampleRate = 22050;
  static const int _poolSize = 4;

  final ValueNotifier<bool> mutedNotifier = ValueNotifier<bool>(false);
  bool get isMuted => mutedNotifier.value;

  bool _prefsLoaded = false;
  List<AudioPlayer>? _pool;
  int _poolIndex = 0;

  final Map<int, Uint8List> _hitCache = <int, Uint8List>{};
  final Map<String, String> _filePathCache = <String, String>{};
  String? _tempDirPath;
  Uint8List? _critCache;
  Uint8List? _milestoneCache;
  Uint8List? _shatterCache;
  Uint8List? _snowballThrowCache;
  Uint8List? _freezeCache;

  Future<void> init() async {
    if (_prefsLoaded) return;
    _prefsLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      mutedNotifier.value = prefs.getBool(_mutedPrefsKey) ?? false;
    } catch (_) {}
  }

  Future<void> toggleMuted() async {
    final next = !mutedNotifier.value;
    mutedNotifier.value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_mutedPrefsKey, next);
    } catch (_) {}
  }

  void playHit(int combo) {
    if (isMuted) return;
    final key = combo.clamp(1, 20);
    final wav = _hitCache.putIfAbsent(key, () => buildHitWav(key));
    _playWav('hit_$key', wav);
  }

  void playCrit() {
    if (isMuted) return;
    _critCache ??= buildCritWav();
    _playWav('crit', _critCache!);
  }

  void playMilestone() {
    if (isMuted) return;
    _milestoneCache ??= buildMilestoneWav();
    _playWav('milestone', _milestoneCache!);
  }

  void playShatter() {
    if (isMuted) return;
    _shatterCache ??= buildShatterWav();
    _playWav('shatter', _shatterCache!);
  }

  void playSnowballThrow() {
    if (isMuted) return;
    _snowballThrowCache ??= buildSnowballThrowWav();
    _playWav('snowball', _snowballThrowCache!);
  }

  void playFreeze() {
    if (isMuted) return;
    _freezeCache ??= buildFreezeWav();
    _playWav('freeze', _freezeCache!);
  }

  void _playWav(String key, Uint8List wav) {
    unawaited(_playWavAsync(key, wav));
  }

  Future<AudioPlayer> _nextPlayer() async {
    if (_pool == null) {
      final players = <AudioPlayer>[];
      final audioContext = AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: false,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.game,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.ambient,
          options: const {AVAudioSessionOptions.mixWithOthers},
        ),
      );
      for (var i = 0; i < _poolSize; i++) {
        final p = AudioPlayer();
        if (!kIsWeb) {
          await p.setAudioContext(audioContext);
          await p.setPlayerMode(PlayerMode.lowLatency);
        }
        players.add(p);
      }
      _pool = players;
    }
    final player = _pool![_poolIndex % _pool!.length];
    _poolIndex++;
    return player;
  }

  Future<String> _ensureTempWavFile(String key, Uint8List wav) async {
    final cached = _filePathCache[key];
    if (cached != null) return cached;
    _tempDirPath ??= (await getTemporaryDirectory()).path;
    final path = '$_tempDirPath/ice_sfx_$key.wav';
    final file = File(path);
    if (!await file.exists()) {
      await file.writeAsBytes(wav, flush: true);
    }
    _filePathCache[key] = path;
    return path;
  }

  Future<void> _playWavAsync(String key, Uint8List wav) async {
    try {
      final player = await _nextPlayer();
      if (kIsWeb) {
        await player.stop();
        await player.play(BytesSource(wav, mimeType: 'audio/wav'));
      } else {
        // Android SoundPool (lowLatency) не поддерживает BytesSource,
        // но мгновенно воспроизводит локальные WAV-файлы через DeviceFileSource.
        final path = await _ensureTempWavFile(key, wav);
        await player.play(DeviceFileSource(path, mimeType: 'audio/wav'));
      }
    } catch (_) {
      // Тихо игнорируем ошибки аудио-движка (например, в headless-тестах).
    }
  }

  // ---------------------------------------------------------------------------
  // Процедурный DSP-синтез (чистые функции для кэширования и тестирования)
  // ---------------------------------------------------------------------------

  static Uint8List buildHitWav(int combo) {
    const durationSec = 0.125;
    final samples = Float64List((sampleRate * durationSec).round());
    _mixHitInto(samples, combo, startOffsetSec: 0.0);
    return _encodeWavPcm16(samples, sampleRate);
  }

  static Uint8List buildCritWav() {
    const notes = [1046.5, 1318.5, 1568.0, 2093.0];
    const stepSec = 0.035;
    const noteDurSec = 0.240;
    final totalSec = (notes.length - 1) * stepSec + noteDurSec + 0.02;
    final samples = Float64List((sampleRate * totalSec).round());

    _mixHitInto(samples, 12, startOffsetSec: 0.0);
    for (var i = 0; i < notes.length; i++) {
      _mixTone(
        samples,
        startSec: i * stepSec,
        durationSec: noteDurSec,
        startFreq: notes[i],
        endFreq: notes[i],
        gain: 0.08,
        triangle: false,
      );
    }
    return _encodeWavPcm16(samples, sampleRate);
  }

  static Uint8List buildMilestoneWav() {
    const notes = [523.25, 659.25, 783.99, 1046.5, 1318.5];
    const stepSec = 0.060;
    const noteDurSec = 0.450;
    final totalSec = (notes.length - 1) * stepSec + noteDurSec + 0.02;
    final samples = Float64List((sampleRate * totalSec).round());

    for (var i = 0; i < notes.length; i++) {
      _mixTone(
        samples,
        startSec: i * stepSec,
        durationSec: noteDurSec,
        startFreq: notes[i],
        endFreq: notes[i],
        gain: 0.085,
        triangle: true,
      );
    }
    return _encodeWavPcm16(samples, sampleRate);
  }

  static Uint8List buildShatterWav() {
    const chordNotes = [523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0];
    const chordDelaySec = 0.140;
    const chordStepSec = 0.055;
    const chordDurSec = 0.750;
    final totalSec =
        chordDelaySec + (chordNotes.length - 1) * chordStepSec + chordDurSec + 0.02;
    final samples = Float64List((sampleRate * totalSec).round());

    // 1. Низкий удар: синус 140 → 34 Гц за 450ms, громкость 0.28
    _mixTone(
      samples,
      startSec: 0.0,
      durationSec: 0.450,
      startFreq: 140.0,
      endFreq: 34.0,
      gain: 0.28,
      triangle: false,
    );

    // 2. Россыпь осколков: highpass-шум (>1600 Гц), 550ms, pow(1 - t/0.55, 1.4), громкость 0.22
    _mixFilteredNoise(
      samples,
      startSec: 0.0,
      durationSec: 0.550,
      decayExponent: 1.4,
      gain: 0.22,
      filter: _BiquadFilter.highpass(
        sampleRate: sampleRate.toDouble(),
        freq: 1600.0,
        q: 0.707,
      ),
      seed: 9012,
    );

    // 3. Праздничный аккорд с задержкой 140ms
    for (var i = 0; i < chordNotes.length; i++) {
      _mixTone(
        samples,
        startSec: chordDelaySec + i * chordStepSec,
        durationSec: chordDurSec,
        startFreq: chordNotes[i],
        endFreq: chordNotes[i],
        gain: 0.09,
        triangle: false,
      );
    }

    return _encodeWavPcm16(samples, sampleRate);
  }

  static Uint8List buildSnowballThrowWav() {
    const durationSec = 0.170;
    final samples = Float64List((sampleRate * durationSec).round());
    _mixTone(
      samples,
      startSec: 0.0,
      durationSec: 0.160,
      startFreq: 620.0,
      endFreq: 220.0,
      gain: 0.11,
      triangle: false,
    );
    return _encodeWavPcm16(samples, sampleRate);
  }

  static Uint8List buildFreezeWav() {
    const notes = [1760.0, 1480.0, 1174.66, 880.0];
    const stepSec = 0.045;
    const noteDurSec = 0.280;
    final totalSec = (notes.length - 1) * stepSec + noteDurSec + 0.02;
    final samples = Float64List((sampleRate * totalSec).round());

    for (var i = 0; i < notes.length; i++) {
      _mixTone(
        samples,
        startSec: i * stepSec,
        durationSec: noteDurSec,
        startFreq: notes[i],
        endFreq: notes[i],
        gain: 0.09,
        triangle: true,
      );
    }
    return _encodeWavPcm16(samples, sampleRate);
  }

  static void _mixHitInto(
    Float64List samples,
    int combo, {
    required double startOffsetSec,
  }) {
    final pitchBoost = math.min(1.45, 1.0 + math.max(0, combo - 1) * 0.025);

    // Слой 1 (ледяной хруст, 55ms): bandpass 2400 * pitchBoost Гц (Q = 1.8), громкость 0.16
    _mixFilteredNoise(
      samples,
      startSec: startOffsetSec,
      durationSec: 0.055,
      decayExponent: 2.2,
      gain: 0.16,
      filter: _BiquadFilter.bandpass(
        sampleRate: sampleRate.toDouble(),
        freq: (2400.0 * pitchBoost).clamp(200.0, sampleRate * 0.45),
        q: 1.8,
      ),
      seed: 1337 + combo * 31,
    );

    // Слой 2 (хрустальный звон, 115ms): triangle 780*pitchBoost -> *1.45 за 75ms, exp decay 0.09 -> 0.001
    final startIdx = (startOffsetSec * sampleRate).round();
    final len = (0.115 * sampleRate).round();
    final f0 = 780.0 * pitchBoost;
    final f1 = f0 * 1.45;
    var phase = 0.0;

    for (var i = 0; i < len; i++) {
      final idx = startIdx + i;
      if (idx >= samples.length) break;
      final t = i / sampleRate;
      final rampFrac = (t / 0.075).clamp(0.0, 1.0);
      // Экспоненциальный свип частоты (как exponentialRampToValueAtTime в Web Audio)
      final freq = f0 * math.pow(f1 / f0, rampFrac).toDouble();
      phase += (2 * math.pi * freq) / sampleRate;
      final normPhase = (phase / (2 * math.pi)) % 1.0;
      final tri = 4.0 * (normPhase - 0.5).abs() - 1.0;
      // Экспоненциальное затухание от 0.09 до 0.001
      final env = 0.09 * math.pow(0.001 / 0.09, t / 0.115).toDouble();
      // Короткий fade-in (2ms) чтобы не было щелчка
      final attack = (t / 0.002).clamp(0.0, 1.0);
      samples[idx] += tri * env * attack;
    }
  }

  static void _mixTone(
    Float64List samples, {
    required double startSec,
    required double durationSec,
    required double startFreq,
    required double endFreq,
    required double gain,
    required bool triangle,
  }) {
    final startIdx = (startSec * sampleRate).round();
    final len = (durationSec * sampleRate).round();
    var phase = 0.0;

    for (var i = 0; i < len; i++) {
      final idx = startIdx + i;
      if (idx >= samples.length) break;
      final t = i / sampleRate;
      final frac = (t / durationSec).clamp(0.0, 1.0);
      final freq = startFreq == endFreq
          ? startFreq
          : startFreq * math.pow(endFreq / startFreq, frac).toDouble();
      phase += (2 * math.pi * freq) / sampleRate;
      final double wave;
      if (triangle) {
        final normPhase = (phase / (2 * math.pi)) % 1.0;
        wave = 4.0 * (normPhase - 0.5).abs() - 1.0;
      } else {
        wave = math.sin(phase);
      }
      final attack = (t / 0.004).clamp(0.0, 1.0);
      final env = gain * math.pow(0.001 / gain, frac).toDouble() * attack;
      samples[idx] += wave * env;
    }
  }

  static void _mixFilteredNoise(
    Float64List samples, {
    required double startSec,
    required double durationSec,
    required double decayExponent,
    required double gain,
    required _BiquadFilter filter,
    required int seed,
  }) {
    final rng = math.Random(seed);
    final startIdx = (startSec * sampleRate).round();
    final len = (durationSec * sampleRate).round();

    for (var i = 0; i < len; i++) {
      final idx = startIdx + i;
      if (idx >= samples.length) break;
      final t = i / sampleRate;
      final raw = rng.nextDouble() * 2.0 - 1.0;
      final env = math.pow((1.0 - t / durationSec).clamp(0.0, 1.0), decayExponent).toDouble();
      final filtered = filter.process(raw);
      samples[idx] += filtered * env * gain;
    }
  }

  static Uint8List _encodeWavPcm16(Float64List samples, int sr) {
    final numSamples = samples.length;
    final dataSize = numSamples * 2;
    final buffer = ByteData(44 + dataSize);

    // RIFF header
    buffer.setUint8(0, 0x52); // R
    buffer.setUint8(1, 0x49); // I
    buffer.setUint8(2, 0x46); // F
    buffer.setUint8(3, 0x46); // F
    buffer.setUint32(4, 36 + dataSize, Endian.little);
    buffer.setUint8(8, 0x57); // W
    buffer.setUint8(9, 0x41); // A
    buffer.setUint8(10, 0x56); // V
    buffer.setUint8(11, 0x45); // E

    // fmt chunk
    buffer.setUint8(12, 0x66); // f
    buffer.setUint8(13, 0x6D); // m
    buffer.setUint8(14, 0x74); // t
    buffer.setUint8(15, 0x20); // ' '
    buffer.setUint32(16, 16, Endian.little); // PCM chunk size
    buffer.setUint16(20, 1, Endian.little); // AudioFormat = 1 (PCM)
    buffer.setUint16(22, 1, Endian.little); // NumChannels = 1 (mono)
    buffer.setUint32(24, sr, Endian.little); // SampleRate
    buffer.setUint32(28, sr * 2, Endian.little); // ByteRate
    buffer.setUint16(32, 2, Endian.little); // BlockAlign
    buffer.setUint16(34, 16, Endian.little); // BitsPerSample

    // data chunk
    buffer.setUint8(36, 0x64); // d
    buffer.setUint8(37, 0x61); // a
    buffer.setUint8(38, 0x74); // t
    buffer.setUint8(39, 0x61); // a
    buffer.setUint32(40, dataSize, Endian.little);

    var offset = 44;
    for (var i = 0; i < numSamples; i++) {
      final clamped = samples[i].clamp(-0.98, 0.98);
      buffer.setInt16(offset, (clamped * 32767.0).round(), Endian.little);
      offset += 2;
    }

    return buffer.buffer.asUint8List();
  }
}

class _BiquadFilter {
  _BiquadFilter(this.b0, this.b1, this.b2, this.a1, this.a2);

  final double b0;
  final double b1;
  final double b2;
  final double a1;
  final double a2;

  double _x1 = 0.0;
  double _x2 = 0.0;
  double _y1 = 0.0;
  double _y2 = 0.0;

  factory _BiquadFilter.bandpass({
    required double sampleRate,
    required double freq,
    required double q,
  }) {
    final w0 = 2.0 * math.pi * freq / sampleRate;
    final alpha = math.sin(w0) / (2.0 * q);
    final cosW0 = math.cos(w0);
    final a0 = 1.0 + alpha;
    return _BiquadFilter(
      alpha / a0,
      0.0,
      -alpha / a0,
      (-2.0 * cosW0) / a0,
      (1.0 - alpha) / a0,
    );
  }

  factory _BiquadFilter.highpass({
    required double sampleRate,
    required double freq,
    required double q,
  }) {
    final w0 = 2.0 * math.pi * freq / sampleRate;
    final alpha = math.sin(w0) / (2.0 * q);
    final cosW0 = math.cos(w0);
    final a0 = 1.0 + alpha;
    return _BiquadFilter(
      ((1.0 + cosW0) / 2.0) / a0,
      (-(1.0 + cosW0)) / a0,
      ((1.0 + cosW0) / 2.0) / a0,
      (-2.0 * cosW0) / a0,
      (1.0 - alpha) / a0,
    );
  }

  double process(double x) {
    final y = b0 * x + b1 * _x1 + b2 * _x2 - a1 * _y1 - a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }
}
