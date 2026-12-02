import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// In-app recorder (both platforms): 16 kHz mono speech, compressed + live loudness level 0..1.
/// Android 10+: Opus/OGG 24 kbps; older Android and iOS: AAC-LC/M4A 32 kbps — ~10× smaller than WAV
/// with no loss in recognition quality.
class VoiceRecorder {
  final _rec = AudioRecorder();
  StreamSubscription<Amplitude>? _ampSub;
  DateTime? _startedAt;
  String? _path;
  /// Loudest level seen (0..1) in the current recording.
  double peak = 0;

  Future<bool> hasPermission() => _rec.hasPermission();

  Future<void> start(void Function(double level) onLevel) async {
    final dir = Directory(p.join((await getApplicationSupportDirectory()).path, 'audio'));
    await dir.create(recursive: true);
    final opus = Platform.isAndroid && await _rec.isEncoderSupported(AudioEncoder.opus);
    final name = 'rec_${DateTime.now().millisecondsSinceEpoch}';
    Future<void> go(bool useOpus) async {
      _path = p.join(dir.path, '$name.${useOpus ? 'ogg' : 'm4a'}');
      await _rec.start(
        RecordConfig(
          encoder: useOpus ? AudioEncoder.opus : AudioEncoder.aacLc,
          sampleRate: 16000,
          numChannels: 1,
          bitRate: useOpus ? 24000 : 32000,
        ),
        path: _path!,
      );
    }
    try {
      await go(opus);
    } catch (_) {
      if (!opus) rethrow;
      await go(false);
    }
    _startedAt = DateTime.now();
    peak = 0;
    _ampSub = _rec.onAmplitudeChanged(const Duration(milliseconds: 50)).listen((a) {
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
