import 'package:flutter/services.dart';

/// Seed key used on first launch, read from `assets/.env` (git-ignored).
/// The native side reads the same file in android/.../DefaultKeys.kt.
Future<String> loadDefaultApiKey() async {
  try {
    final env = await rootBundle.loadString('assets/.env');
    for (final line in env.split('\n')) {
      final t = line.trim();
      if (t.startsWith('GEMINI_API_KEY='))
        return t.substring('GEMINI_API_KEY='.length).trim();
    }
  } catch (_) {}
  return '';
}
