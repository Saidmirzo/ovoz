import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'default_keys.dart';
import 'native_bridge.dart';

class ApiKey {
  const ApiKey({required this.id, required this.name, required this.key});
  final String id;
  final String name;
  final String key;

  String get masked => key.length <= 10
      ? '••••'
      : '${key.substring(0, 6)}••••${key.substring(key.length - 4)}';

  ApiKey copyWith({String? name, String? key}) =>
      ApiKey(id: id, name: name ?? this.name, key: key ?? this.key);
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'key': key};
  factory ApiKey.fromJson(Map<String, dynamic> j) => ApiKey(
    id: j['id'] as String,
    name: j['name'] as String? ?? 'Kalit',
    key: j['key'] as String? ?? '',
  );
}

class ModelOption {
  const ModelOption(this.id, this.title, this.subtitle);
  final String id;
  final String title;
  final String subtitle;
}

const kModels = [
  ModelOption(
    'gemini-3.5-flash',
    'Gemini 3.5 Flash',
    'Eng aniq va muvozanatli · tavsiya etiladi',
  ),
  ModelOption(
    'gemini-3.8-flash',
    'Gemini 3.8 Flash',
    'Eng yangi model · biroz sekinroq',
  ),
  ModelOption(
    'gemini-3.5-transcribe',
    'Gemini 3.5 Transcribe',
    'Faqat transkripsiya uchun · eng tez',
  ),
  ModelOption(
    'gemini-flash-lite-latest',
    'Gemini Flash Lite',
    'Yengil va tejamkor',
  ),
];

/// Persisted as one JSON string ("ovoz_settings") so the Android service can read it too.
@immutable
class AppSettings {
  const AppSettings({
    this.showResult = true,
    this.autoCopy = true,
    this.autoHideSec = 8,
    this.model = 'gemini-3.5-flash',
    this.haptics = true,
    this.script = 'latin',
    this.apostrophe = 'simple',
    this.saveAudio = true,
    this.keyFallback = true,
    this.bubbleSize = 54,
    this.idleOpacity = 0.9,
    this.keys = const [],
    this.activeKeyId,
    this.hotkey,
    this.pasteAtCursor = true,
    this.nearCursor = true,
    this.desktopBubble = false,
  });

  final bool showResult;
  final bool autoCopy;
  final int autoHideSec;
  final String model;
  final bool haptics;
  final String script; // latin | cyrillic
  final String apostrophe; // simple | official
  final bool saveAudio;
  final bool keyFallback;
  final int bubbleSize;
  final double idleOpacity;
  final List<ApiKey> keys;
  final String? activeKeyId;

  // --- desktop (macOS / Windows / Linux)
  /// Global shortcut as `HotKey.toJson()`; null = platform default.
  final Map<String, dynamic>? hotkey;

  /// Paste the text where the text cursor was when recording started.
  final bool pasteAtCursor;

  /// Show the recording overlay next to the text cursor.
  final bool nearCursor;

  /// Keep the floating mic button on screen.
  final bool desktopBubble;

  ApiKey? get activeKey {
    for (final k in keys) {
      if (k.id == activeKeyId) return k;
    }
    return keys.isEmpty ? null : keys.first;
  }

  /// Active key first, then the rest if fallback is on.
  List<ApiKey> get orderedKeys {
    final a = activeKey;
    if (a == null) return const [];
    return keyFallback ? [a, ...keys.where((k) => k.id != a.id)] : [a];
  }

  AppSettings copyWith({
    bool? showResult,
    bool? autoCopy,
    int? autoHideSec,
    String? model,
    bool? haptics,
    String? script,
    String? apostrophe,
    bool? saveAudio,
    bool? keyFallback,
    int? bubbleSize,
    double? idleOpacity,
    List<ApiKey>? keys,
    String? activeKeyId,
    bool clearActive = false,
    Map<String, dynamic>? hotkey,
    bool clearHotkey = false,
    bool? pasteAtCursor,
    bool? nearCursor,
    bool? desktopBubble,
  }) => AppSettings(
    showResult: showResult ?? this.showResult,
    autoCopy: autoCopy ?? this.autoCopy,
    autoHideSec: autoHideSec ?? this.autoHideSec,
    model: model ?? this.model,
    haptics: haptics ?? this.haptics,
    script: script ?? this.script,
    apostrophe: apostrophe ?? this.apostrophe,
    saveAudio: saveAudio ?? this.saveAudio,
    keyFallback: keyFallback ?? this.keyFallback,
    bubbleSize: bubbleSize ?? this.bubbleSize,
    idleOpacity: idleOpacity ?? this.idleOpacity,
    keys: keys ?? this.keys,
    activeKeyId: clearActive ? null : (activeKeyId ?? this.activeKeyId),
    hotkey: clearHotkey ? null : (hotkey ?? this.hotkey),
    pasteAtCursor: pasteAtCursor ?? this.pasteAtCursor,
    nearCursor: nearCursor ?? this.nearCursor,
    desktopBubble: desktopBubble ?? this.desktopBubble,
  );

  Map<String, dynamic> toJson() => {
    'showResult': showResult,
    'autoCopy': autoCopy,
    'autoHideSec': autoHideSec,
    'model': model,
    'haptics': haptics,
    'script': script,
    'apostrophe': apostrophe,
    'saveAudio': saveAudio,
    'keyFallback': keyFallback,
    'bubbleSize': bubbleSize,
    'idleOpacity': idleOpacity,
    'keys': keys.map((k) => k.toJson()).toList(),
    'activeKeyId': activeKeyId,
    'hotkey': hotkey,
    'pasteAtCursor': pasteAtCursor,
    'nearCursor': nearCursor,
    'desktopBubbleOn': desktopBubble,
  };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
    showResult: j['showResult'] as bool? ?? true,
    autoCopy: j['autoCopy'] as bool? ?? true,
    autoHideSec: (j['autoHideSec'] as num?)?.toInt() ?? 8,
    model: j['model'] as String? ?? 'gemini-3.5-flash',
    haptics: j['haptics'] as bool? ?? true,
    script: j['script'] as String? ?? 'latin',
    apostrophe: j['apostrophe'] as String? ?? 'simple',
    saveAudio: j['saveAudio'] as bool? ?? true,
    keyFallback: j['keyFallback'] as bool? ?? true,
    bubbleSize: (j['bubbleSize'] as num?)?.toInt() ?? 54,
    idleOpacity: (j['idleOpacity'] as num?)?.toDouble() ?? 0.9,
    keys: ((j['keys'] as List?) ?? const [])
        .map((e) => ApiKey.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    activeKeyId: j['activeKeyId'] as String?,
    hotkey: j['hotkey'] == null
        ? null
        : Map<String, dynamic>.from(j['hotkey'] as Map),
    pasteAtCursor: j['pasteAtCursor'] as bool? ?? true,
    nearCursor: j['nearCursor'] as bool? ?? true,
    desktopBubble: j['desktopBubbleOn'] as bool? ?? false,
  );
}

class SettingsController extends ChangeNotifier {
  static const _prefKey = 'ovoz_settings';
  late SharedPreferences _prefs;
  AppSettings _s = const AppSettings();
  AppSettings get value => _s;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs.getString(_prefKey);
    if (raw == null) {
      final seed = await loadDefaultApiKey();
      _s = seed.isEmpty
          ? const AppSettings()
          : AppSettings(
              keys: [ApiKey(id: 'default', name: 'Asosiy kalit', key: seed)],
              activeKeyId: 'default',
            );
      await _persist();
    } else {
      try {
        _s = AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        _s = const AppSettings();
      }
    }
    notifyListeners();
  }

  Future<void> update(AppSettings Function(AppSettings) fn) async {
    _s = fn(_s);
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    await _prefs.setString(_prefKey, jsonEncode(_s.toJson()));
    await NativeBridge.instance.settingsChanged();
  }

  // --- keys
  Future<void> addKey(String name, String key) => update((s) {
    final k = ApiKey(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      key: key.trim(),
    );
    return s.copyWith(
      keys: [...s.keys, k],
      activeKeyId: s.keys.isEmpty ? k.id : s.activeKeyId,
    );
  });

  Future<void> editKey(String id, {String? name, String? key}) => update(
    (s) => s.copyWith(
      keys: [
        for (final k in s.keys)
          k.id == id ? k.copyWith(name: name, key: key?.trim()) : k,
      ],
    ),
  );

  Future<void> deleteKey(String id) => update((s) {
    final keys = s.keys.where((k) => k.id != id).toList();
    final active = s.activeKeyId == id
        ? (keys.isEmpty ? null : keys.first.id)
        : s.activeKeyId;
    return active == null
        ? s.copyWith(keys: keys, clearActive: true)
        : s.copyWith(keys: keys, activeKeyId: active);
  });

  Future<void> setActiveKey(String id) =>
      update((s) => s.copyWith(activeKeyId: id));
}
