import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'gemini.dart';
import 'history.dart';
import 'native_bridge.dart';
import 'settings.dart';

class AppState extends ChangeNotifier {
  AppState._();
  static final instance = AppState._();

  final settings = SettingsController();
  List<HistoryEntry> history = [];
  String query = '';
  bool bubbleRunning = false;
  bool overlayGranted = false;

  /// Start the bubble automatically once the user returns with the overlay permission.
  bool pendingBubbleStart = false;

  Future<void> init() async {
    await settings.load();
    await refreshHistory();
    await refreshBubble();
    NativeBridge.instance.events.listen((e) {
      if (e == 'history' || e == 'resume') refreshHistory();
      if (e == 'bubble' || e == 'resume') refreshBubble();
    });
  }

  Future<void> refreshHistory() async {
    history = await HistoryDb.instance.all(query: query);
    notifyListeners();
  }

  Future<void> refreshBubble() async {
    final b = NativeBridge.instance;
    bubbleRunning = await b.isBubbleRunning();
    overlayGranted = await b.canDrawOverlays();
    if (pendingBubbleStart && overlayGranted && !bubbleRunning) {
      pendingBubbleStart = false;
      await b.startBubble();
      await Future.delayed(const Duration(milliseconds: 400));
      bubbleRunning = await b.isBubbleRunning();
    }
    notifyListeners();
  }

  Future<void> setQuery(String q) async {
    query = q;
    await refreshHistory();
  }

  /// Transcribes a recorded file, stores it in history and copies it if enabled.
  /// Returns the stored entry (status ok or error).
  Future<HistoryEntry> transcribe(
    File file,
    int durationMs, {
    HistoryEntry? existing,
  }) async {
    final s = settings.value;
    final sw = Stopwatch()..start();
    final db = HistoryDb.instance;
    try {
      final r = await Gemini.transcribe(file, s);
      final latency = sw.elapsedMilliseconds;
      String? audio = file.path;
      if (!s.saveAudio) {
        try {
          await file.delete();
        } catch (_) {}
        audio = null;
      }
      if (s.autoCopy) await Clipboard.setData(ClipboardData(text: r.text));
      int id;
      if (existing != null) {
        id = existing.id;
        await db.update(id, {
          'text': r.text,
          'model': r.model,
          'status': 'ok',
          'error': null,
          'latency_ms': latency,
          'audio_path': audio,
        });
      } else {
        id = await db.insert(
          text: r.text,
          durationMs: durationMs,
          model: r.model,
          audioPath: audio,
          status: 'ok',
          source: 'app',
          latencyMs: latency,
        );
      }
      await refreshHistory();
      return history.firstWhere(
        (e) => e.id == id,
        orElse: () =>
            _fake(id, r.text, durationMs, r.model, 'ok', null, latency, audio),
      );
    } catch (e) {
      final msg = e is TranscribeException ? e.message : 'Xatolik: $e';
      final latency = sw.elapsedMilliseconds;
      int id;
      if (existing != null) {
        id = existing.id;
        await db.update(id, {
          'status': 'error',
          'error': msg,
          'latency_ms': latency,
        });
      } else {
        id = await db.insert(
          text: '',
          durationMs: durationMs,
          audioPath: file.path,
          status: 'error',
          error: msg,
          source: 'app',
          latencyMs: latency,
        );
      }
      await refreshHistory();
      return history.firstWhere(
        (e) => e.id == id,
        orElse: () =>
            _fake(id, '', durationMs, null, 'error', msg, latency, file.path),
      );
    }
  }

  HistoryEntry _fake(
    int id,
    String text,
    int dur,
    String? model,
    String status,
    String? err,
    int lat,
    String? audio,
  ) => HistoryEntry(
    id: id,
    createdAt: DateTime.now(),
    text: text,
    durationMs: dur,
    model: model,
    audioPath: audio,
    status: status,
    error: err,
    source: 'app',
    latencyMs: lat,
  );

  Future<HistoryEntry?> retry(HistoryEntry e) async {
    if (!e.hasAudio) return null;
    return transcribe(File(e.audioPath!), e.durationMs, existing: e);
  }

  Future<void> delete(HistoryEntry e) async {
    await HistoryDb.instance.delete(e);
    await refreshHistory();
  }

  Future<void> clearHistory() async {
    await HistoryDb.instance.clear();
    await refreshHistory();
  }
}
