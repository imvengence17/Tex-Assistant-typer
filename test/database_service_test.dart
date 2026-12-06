import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vox_pilot/settings/app_settings.dart';
import 'package:vox_pilot/storage/history_models.dart';
import 'package:vox_pilot/storage/local_database_service.dart';
import 'package:vox_pilot/storage/postgres_sync_service.dart';

class _FakePostgresConnector implements PostgresConnector {
  bool schemaCreated = false;
  final List<HistoryEntry> syncedEntries = [];

  @override
  Future<void> ensureSchema(PostgresConfig config, String password) async {
    schemaCreated = true;
  }

  @override
  Future<int> upsertEntries(
    PostgresConfig config,
    String password,
    List<HistoryEntry> entries,
  ) async {
    syncedEntries.addAll(entries);
    return entries.length;
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  test('SQLite persists settings, opt-in history, and purges expired rows', () async {
    final db = LocalDatabaseService(
      databaseFactory: databaseFactoryFfi,
      dbPathOverride: inMemoryDatabasePath,
    );
    await db.initialize();

    final settings = AppSettings(database: db);
    await settings.initialize();
    expect(settings.saveTextHistory, isFalse);

    settings.setSaveTextHistory(true);
    settings.setHistoryRetentionDays(7);

    final oldEntry = HistoryEntry(
      id: 'old',
      mode: 'Dictation',
      intent: 'dictation',
      rawTranscript: 'old raw',
      outputText: 'old output',
      createdAt: DateTime.now().subtract(const Duration(days: 30)),
    );
    final recentEntry = HistoryEntry(
      id: 'new',
      mode: 'Dictation',
      intent: 'dictation',
      rawTranscript: 'new raw',
      outputText: 'new output',
      createdAt: DateTime.now(),
    );

    await db.insertHistory(oldEntry);
    await db.insertHistory(recentEntry);
    expect((await db.listHistory()).length, 2);

    final purged = await db.purgeExpiredHistory(7);
    expect(purged, 1);
    final remaining = await db.listHistory();
    expect(remaining.length, 1);
    expect(remaining.first.id, 'new');

    await db.close();
  });

  test('PostgresSyncService blocks sync when offline-only and syncs when enabled', () async {
    final connector = _FakePostgresConnector();
    final syncService = PostgresSyncService(connector: connector);

    const config = PostgresConfig(
      enabled: true,
      host: 'localhost',
      port: 5432,
      database: 'voxpilot',
      username: 'postgres',
    );
    final entry = HistoryEntry(
      id: '1',
      mode: 'Dictation',
      intent: 'dictation',
      rawTranscript: 'hello',
      outputText: 'Hello.',
      createdAt: DateTime(2026, 1, 1),
    );

    final blocked = await syncService.syncHistory(
      config: config,
      password: 'secret',
      offlineOnlyMode: true,
      isOnline: true,
      entries: [entry],
    );
    expect(blocked.$1, 0);
    expect(blocked.$2, contains('Offline-Only Mode'));

    final ok = await syncService.syncHistory(
      config: config,
      password: 'secret',
      offlineOnlyMode: false,
      isOnline: true,
      entries: [entry],
    );
    expect(ok.$1, 1);
    expect(ok.$2, isNull);
    expect(connector.syncedEntries.length, 1);
  });
}
