import 'package:postgres/postgres.dart';

import 'history_models.dart';

/// Abstraction over PostgreSQL connections for clean unit testing.
abstract class PostgresConnector {
  Future<void> ensureSchema(PostgresConfig config, String password);
  Future<int> upsertEntries(
    PostgresConfig config,
    String password,
    List<HistoryEntry> entries,
  );
}

/// Live PostgreSQL connector using `package:postgres`.
class LivePostgresConnector implements PostgresConnector {
  Future<Connection> _open(PostgresConfig config, String password) {
    return Connection.open(
      Endpoint(
        host: config.host.trim(),
        port: config.port,
        database: config.database.trim(),
        username: config.username.trim(),
        password: password,
      ),
      settings: ConnectionSettings(
        sslMode: config.useSsl ? SslMode.require : SslMode.disable,
        connectTimeout: const Duration(seconds: 8),
      ),
    );
  }

  @override
  Future<void> ensureSchema(PostgresConfig config, String password) async {
    final conn = await _open(config, password);
    try {
      await conn.execute('''
        CREATE TABLE IF NOT EXISTS voxpilot_history (
          id TEXT PRIMARY KEY,
          mode TEXT NOT NULL,
          intent TEXT NOT NULL,
          raw_transcript TEXT NOT NULL,
          output_text TEXT NOT NULL,
          created_at TIMESTAMPTZ NOT NULL
        )
      ''');
    } finally {
      await conn.close();
    }
  }

  @override
  Future<int> upsertEntries(
    PostgresConfig config,
    String password,
    List<HistoryEntry> entries,
  ) async {
    if (entries.isEmpty) return 0;
    final conn = await _open(config, password);
    try {
      await conn.execute('''
        CREATE TABLE IF NOT EXISTS voxpilot_history (
          id TEXT PRIMARY KEY,
          mode TEXT NOT NULL,
          intent TEXT NOT NULL,
          raw_transcript TEXT NOT NULL,
          output_text TEXT NOT NULL,
          created_at TIMESTAMPTZ NOT NULL
        )
      ''');

      var synced = 0;
      for (final entry in entries) {
        await conn.execute(
          Sql.named('''
            INSERT INTO voxpilot_history (
              id, mode, intent, raw_transcript, output_text, created_at
            ) VALUES (
              @id, @mode, @intent, @raw, @output, @created_at
            )
            ON CONFLICT (id) DO NOTHING
          '''),
          parameters: {
            'id': entry.id,
            'mode': entry.mode,
            'intent': entry.intent,
            'raw': entry.rawTranscript,
            'output': entry.outputText,
            'created_at': entry.createdAt.toUtc(),
          },
        );
        synced++;
      }
      return synced;
    } finally {
      await conn.close();
    }
  }
}

/// Optional, explicit-consent PostgreSQL sync service.
class PostgresSyncService {
  PostgresSyncService({PostgresConnector? connector})
      : _connector = connector ?? LivePostgresConnector();

  final PostgresConnector _connector;

  Future<String?> testConnection({
    required PostgresConfig config,
    required String password,
    required bool offlineOnlyMode,
  }) async {
    if (offlineOnlyMode) {
      return 'Offline-Only Mode is enabled. Disable it to test PostgreSQL.';
    }
    if (!config.isConfigured) {
      return 'Enter host, port, database, and username first.';
    }
    try {
      await _connector.ensureSchema(config, password);
      return null;
    } catch (error) {
      return 'PostgreSQL connection failed: $error';
    }
  }

  Future<(int synced, String? error)> syncHistory({
    required PostgresConfig config,
    required String password,
    required bool offlineOnlyMode,
    required bool isOnline,
    required List<HistoryEntry> entries,
  }) async {
    if (offlineOnlyMode) {
      return (0, 'Blocked: Offline-Only Mode is enabled.');
    }
    if (!config.enabled || !config.isConfigured) {
      return (0, 'PostgreSQL sync is not enabled or configured.');
    }
    if (!isOnline) {
      return (0, 'Device is offline. Connect to sync with PostgreSQL.');
    }
    try {
      final count = await _connector.upsertEntries(config, password, entries);
      return (count, null);
    } catch (error) {
      return (0, 'PostgreSQL sync failed: $error');
    }
  }
}
