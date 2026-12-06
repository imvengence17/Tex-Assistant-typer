/// A locally persisted (opt-in) dictation or assistant interaction entry.
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.mode,
    required this.intent,
    required this.rawTranscript,
    required this.outputText,
    required this.createdAt,
  });

  final String id;
  final String mode;
  final String intent;
  final String rawTranscript;
  final String outputText;
  final DateTime createdAt;

  Map<String, Object?> toSqliteMap() => {
        'id': id,
        'mode': mode,
        'intent': intent,
        'raw_transcript': rawTranscript,
        'output_text': outputText,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory HistoryEntry.fromSqliteMap(Map<String, Object?> map) {
    return HistoryEntry(
      id: map['id'] as String,
      mode: map['mode'] as String,
      intent: map['intent'] as String,
      rawTranscript: map['raw_transcript'] as String,
      outputText: map['output_text'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map['created_at'] as int,
      ),
    );
  }
}

/// Connection configuration for optional user-hosted PostgreSQL sync.
class PostgresConfig {
  const PostgresConfig({
    this.enabled = false,
    this.host = 'localhost',
    this.port = 5432,
    this.database = 'voxpilot',
    this.username = 'postgres',
    this.useSsl = false,
  });

  final bool enabled;
  final String host;
  final int port;
  final String database;
  final String username;
  final bool useSsl;

  bool get isConfigured =>
      host.trim().isNotEmpty &&
      database.trim().isNotEmpty &&
      username.trim().isNotEmpty &&
      port > 0;

  PostgresConfig copyWith({
    bool? enabled,
    String? host,
    int? port,
    String? database,
    String? username,
    bool? useSsl,
  }) {
    return PostgresConfig(
      enabled: enabled ?? this.enabled,
      host: host ?? this.host,
      port: port ?? this.port,
      database: database ?? this.database,
      username: username ?? this.username,
      useSsl: useSsl ?? this.useSsl,
    );
  }
}
