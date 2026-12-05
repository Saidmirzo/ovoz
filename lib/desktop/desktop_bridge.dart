import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Text cursor (or focused field) in the same logical coordinates window_manager uses.
class CaretInfo {
  const CaretInfo(this.rect, this.isCaret);
  final Rect rect;

  /// false = only the focused field is known, not the exact caret.
  final bool isCaret;
}

/// Wraps the native "uz.ovoz/desktop" channel (macOS: DesktopChannel.swift,
/// Windows: desktop_channel.cpp, Linux: desktop_channel.cc).
class DesktopBridge {
  DesktopBridge._() {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'event') _events.add(call.arguments as String);
    });
  }
  static final instance = DesktopBridge._();

  static const _ch = MethodChannel('uz.ovoz/desktop');
  final _events = StreamController<String>.broadcast();

  /// "reopen" (macOS Dock icon clicked).
  Stream<String> get events => _events.stream;

  Future<T?> _call<T>(String m, [Map<String, Object?>? args]) async {
    try {
      return await _ch.invokeMethod<T>(m, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Remembers the app/window currently being typed in, so the text can be pasted back there.
  Future<bool> captureTarget() async =>
      await _call<bool>('captureTarget') ?? false;

  Future<CaretInfo?> caretRect(double devicePixelRatio) async {
    final m = await _call<Map>('caretRect');
    if (m == null) return null;
    final scale = (m['physical'] == true && devicePixelRatio > 0)
        ? devicePixelRatio
        : 1.0;
    final r = Rect.fromLTWH(
      (m['x'] as num).toDouble() / scale,
      (m['y'] as num).toDouble() / scale,
      (m['w'] as num).toDouble() / scale,
      (m['h'] as num).toDouble() / scale,
    );
    return CaretInfo(r, m['kind'] == 'caret');
  }

  /// Sends the system paste shortcut to the captured app. false = not possible (no permission / Wayland).
  Future<bool> paste() async => await _call<bool>('paste') ?? false;

  /// macOS Accessibility permission (needed for paste and caret). Always true elsewhere.
  Future<bool> isTrusted({bool prompt = false}) async => Platform.isMacOS
      ? (await _call<bool>('isTrusted', {'prompt': prompt}) ?? false)
      : true;

  Future<void> openAccessibilitySettings() =>
      _call('openAccessibilitySettings');

  /// Linux only: Wayland sessions cannot paste into other apps.
  Future<bool> isWayland() async =>
      Platform.isLinux && (await _call<bool>('isWayland') ?? false);

  Future<void> showInactive() => _call('showInactive');
  Future<void> activate() => _call('activate');
  Future<void> setOverlay(bool on) => _call('setOverlay', {'on': on});
  Future<void> setDockIcon(bool visible) =>
      _call('setDockIcon', {'visible': visible});
}
