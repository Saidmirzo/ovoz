import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Android-only bridge to the floating bubble service. All calls are no-ops on iOS.
class NativeBridge {
  NativeBridge._() {
    if (Platform.isAndroid) {
      _ch.setMethodCallHandler((call) async {
        switch (call.method) {
          case 'event':
            _events.add(call.arguments as String);
          case 'openTab':
            _tabs.add(call.arguments as String);
        }
      });
    }
  }
  static final instance = NativeBridge._();

  static const _ch = MethodChannel('uz.ovoz/native');
  final _events = StreamController<String>.broadcast();
  final _tabs = StreamController<String>.broadcast();

  /// "history" | "bubble" | "resume"
  Stream<String> get events => _events.stream;
  Stream<String> get openTab => _tabs.stream;

  bool get supportsBubble => Platform.isAndroid;

  Future<bool> canDrawOverlays() async => supportsBubble
      ? (await _ch.invokeMethod<bool>('canDrawOverlays') ?? false)
      : false;
  Future<void> requestOverlay() async {
    if (supportsBubble) await _ch.invokeMethod('requestOverlay');
  }

  Future<bool> isBubbleRunning() async => supportsBubble
      ? (await _ch.invokeMethod<bool>('isBubbleRunning') ?? false)
      : false;
  Future<bool> startBubble() async => supportsBubble
      ? (await _ch.invokeMethod<bool>('startBubble') ?? false)
      : false;
  Future<void> stopBubble() async {
    if (supportsBubble) await _ch.invokeMethod('stopBubble');
  }

  Future<void> settingsChanged() async {
    if (supportsBubble) await _ch.invokeMethod('settingsChanged');
  }

  Future<void> moveToBackground() async {
    if (supportsBubble) await _ch.invokeMethod('moveToBackground');
  }

  Future<String?> initialTab() async =>
      supportsBubble ? _ch.invokeMethod<String>('initialTab') : null;
}
