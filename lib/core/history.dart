import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show sqfliteFfiInit, databaseFactoryFfi;

class HistoryEntry {
  HistoryEntry({
    required this.id,
    required this.createdAt,
    required this.text,
    required this.durationMs,
    this.model,
    this.audioPath,
    required this.status,
    this.error,
    required this.source,
    required this.latencyMs,
  });

  final int id;
  final DateTime createdAt;
  final String text;
  final int durationMs;
  final String? model;
  final String? audioPath;
  final String status;
  final String? error;
  final String source;
  final int latencyMs;

  bool get isError => status == 'error';
  bool get hasAudio => audioPath != null && File(audioPath!).existsSync();

  factory HistoryEntry.fromRow(Map<String, Object?> r) => HistoryEntry(
    id: r['id'] as int,
    createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
    text: r['text'] as String? ?? '',
    durationMs: r['duration_ms'] as int? ?? 0,
    model: r['model'] as String?,
    audioPath: r['audio_path'] as String?,
    status: r['status'] as String? ?? 'ok',
    error: r['error'] as String?,
    source: r['source'] as String? ?? 'app',
    latencyMs: r['latency_ms'] as int? ?? 0,
  );
}

/// Shared with the Android bubble service (same file + schema, see Store.kt).
class HistoryDb {
  HistoryDb._();
  static final instance = HistoryDb._();
  Database? _db;

  static const _create = '''CREATE TABLE IF NOT EXISTS history (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      created_at INTEGER NOT NULL,
      text TEXT NOT NULL DEFAULT '',
      duration_ms INTEGER NOT NULL DEFAULT 0,
      model TEXT,
      audio_path TEXT,
      status TEXT NOT NULL DEFAULT 'ok',
      error TEXT,
      source TEXT NOT NULL DEFAULT 'app',
      latency_ms INTEGER NOT NULL DEFAULT 0
    )''';

  Future<Database> get db async {
    if (_db != null) return _db!;
    final String path;
    DatabaseFactory factory = databaseFactory;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      // Desktop: bundled SQLite through FFI, stored next to the app's other data.
      if (Platform.isWindows || Platform.isLinux) {
        sqfliteFfiInit();
        factory = databaseFactoryFfi;
      }
      final dir = await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      path = p.join(dir.path, 'ovoz.db');
    } else {
      // Mobile: same file the Android bubble service writes to (Store.kt).
      path = p.join(await getDatabasesPath(), 'ovoz.db');
    }
    _db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (d, _) => d.execute(_create),
        onOpen: (d) => d.execute(_create),
      ),
    );
    return _db!;
  }

  Future<List<HistoryEntry>> all({String query = ''}) async {
    final d = await db;
    final rows = query.trim().isEmpty
        ? await d.query('history', orderBy: 'created_at DESC')
        : await d.query(
            'history',
            where: 'text LIKE ?',
            whereArgs: ['%${query.trim()}%'],
            orderBy: 'created_at DESC',
          );
    return rows.map(HistoryEntry.fromRow).toList();
  }

  Future<int> insert({
    required String text,
    required int durationMs,
    String? model,
    String? audioPath,
    required String status,
    String? error,
    required String source,
    int latencyMs = 0,
  }) async {
    final d = await db;
    return d.insert('history', {
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'text': text,
      'duration_ms': durationMs,
      'model': model,
      'audio_path': audioPath,
      'status': status,
      'error': error,
      'source': source,
      'latency_ms': latencyMs,
    });
  }

  Future<void> update(int id, Map<String, Object?> values) async {
    final d = await db;
    await d.update('history', values, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> delete(HistoryEntry e) async {
    final d = await db;
    await d.delete('history', where: 'id = ?', whereArgs: [e.id]);
    if (e.audioPath != null) {
      try {
        await File(e.audioPath!).delete();
      } catch (_) {}
    }
  }

  Future<void> clear() async {
    final d = await db;
    final rows = await d.query('history', columns: ['audio_path']);
    for (final r in rows) {
      final path = r['audio_path'] as String?;
      if (path != null) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
    }
    await d.delete('history');
  }
}
