import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Recorder used inside the app (all platforms) and by the desktop overlay:
/// 16 kHz mono speech, compressed while recording, plus a live loudness level 0..1.
/// Opus/OGG 24 kbps where available (Android 10+, Linux with ffmpeg), otherwise AAC-LC/M4A 32 kbps
/// (iOS, macOS, Windows, older Android), WAV only as a last resort — ~7× smaller than WAV.
class VoiceRecorder {
  final _rec = AudioRecorder();
  StreamSubscription<Amplitude>? _ampSub;
  DateTime? _startedAt;
  String? _path;

  /// Loudest level seen (0..1) in the current recording.
  double peak = 0;

  Future<bool> hasPermission() => _rec.hasPermission();

  Future<bool> _safeSupported(AudioEncoder e) async {
    try {
      return await _rec.isEncoderSupported(e);
    } catch (_) {
      return false;
    }
  }

  Future<void> start(void Function(double level) onLevel) async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'audio'),
    );
    await dir.create(recursive: true);
    final name = 'rec_${DateTime.now().millisecondsSinceEpoch}';
    final candidates = <(AudioEncoder, String, int)>[
      if (Platform.isAndroid || Platform.isLinux)
        (AudioEncoder.opus, 'ogg', 24000),
      (AudioEncoder.aacLc, 'm4a', 32000),
      (AudioEncoder.wav, 'wav', 256000),
    ];
    Object? lastError;
    for (final (enc, ext, bitRate) in candidates) {
      if (enc != AudioEncoder.wav && !await _safeSupported(enc)) continue;
      _path = p.join(dir.path, '$name.$ext');
      try {
        await _rec.start(
          RecordConfig(
            encoder: enc,
            sampleRate: 16000,
            numChannels: 1,
            bitRate: bitRate,
          ),
          path: _path!,
        );
        lastError = null;
        break;
      } catch (e) {
        lastError = e;
      }
    }
    if (lastError != null) throw lastError;
    _startedAt = DateTime.now();
    peak = 0;
    _ampSub = _rec.onAmplitudeChanged(const Duration(milliseconds: 50)).listen((
      a,
    ) {
      final db = a.current.isFinite ? a.current : -90.0;
      final l = ((db + 55) / 45).clamp(0.0, 1.0);
      if (l > peak) peak = l;
      onLevel(l);
    });
  }

  /// Returns (file, durationMs) or null if nothing was recorded.
  Future<(File, int)?> stop() async {
    await _ampSub?.cancel();
    _ampSub = null;
    final path = await _rec.stop();
    final started = _startedAt;
    _startedAt = null;
    if (path == null || started == null) return null;
    return (File(path), DateTime.now().difference(started).inMilliseconds);
  }

  Future<void> cancel() async {
    await _ampSub?.cancel();
    await _rec.cancel();
    _startedAt = null;
  }

  Future<void> dispose() => _rec.dispose();
}
