import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'history_models.dart';

/// Local-first SQLite database for settings and opt-in interaction history.
class LocalDatabaseService {
  LocalDatabaseService({
    DatabaseFactory? databaseFactory,
    String? dbPathOverride,
  })  : _databaseFactoryOverride = databaseFactory,
        _dbPathOverride = dbPathOverride;

  final DatabaseFactory? _databaseFactoryOverride;
  final String? _dbPathOverride;
  Database? _db;

  bool get isOpen => _db != null && _db!.isOpen;

  Future<void> initialize() async {
    if (_db != null && _db!.isOpen) return;

    DatabaseFactory factory;
    if (_databaseFactoryOverride != null) {
      factory = _databaseFactoryOverride;
    } else if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      factory = databaseFactoryFfi;
    } else {
      factory = databaseFactory;
    }

    String dbPath;
    if (_dbPathOverride != null) {
      dbPath = _dbPathOverride;
    } else {
      final supportDir = await getApplicationSupportDirectory();
      dbPath = '${supportDir.path}${Platform.pathSeparator}vox_pilot.db';
    }

    _db = await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE app_settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE history_entries (
              id TEXT PRIMARY KEY,
              mode TEXT NOT NULL,
              intent TEXT NOT NULL,
              raw_transcript TEXT NOT NULL,
              output_text TEXT NOT NULL,
              created_at INTEGER NOT NULL
            )
          ''');
        },
      ),
    );
  }

  Future<Map<String, String>> loadAllSettings() async {
    final db = _db;
    if (db == null) return {};
    final rows = await db.query('app_settings');
    return {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
  }

  Future<void> saveSetting(String key, String value) async {
    final db = _db;
    if (db == null) return;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertHistory(HistoryEntry entry) async {
    final db = _db;
    if (db == null) return;
    await db.insert(
      'history_entries',
      entry.toSqliteMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<HistoryEntry>> listHistory({int limit = 100}) async {
    final db = _db;
    if (db == null) return [];
    final rows = await db.query(
      'history_entries',
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(HistoryEntry.fromSqliteMap).toList();
  }

  Future<void> deleteHistoryEntry(String id) async {
    final db = _db;
    if (db == null) return;
    await db.delete('history_entries', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> clearAllHistory() async {
    final db = _db;
    if (db == null) return 0;
    return db.delete('history_entries');
  }

  Future<int> purgeExpiredHistory(int retentionDays) async {
    final db = _db;
    if (db == null) return 0;
    if (retentionDays <= 0) {
      return clearAllHistory();
    }
    final cutoff = DateTime.now()
        .subtract(Duration(days: retentionDays))
        .millisecondsSinceEpoch;
    return db.delete(
      'history_entries',
      where: 'created_at < ?',
      whereArgs: [cutoff],
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
