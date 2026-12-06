import 'package:flutter/foundation.dart';

import '../storage/history_models.dart';
import '../storage/local_database_service.dart';

/// Holds user-configurable privacy, retention, and database preferences.
class AppSettings extends ChangeNotifier {
  AppSettings({LocalDatabaseService? database}) : _database = database;

  final LocalDatabaseService? _database;

  bool _offlineOnlyMode = true;
  bool _saveRecordingsLocally = true;
  bool _saveTextHistory = false;
  int _historyRetentionDays = 7;
  bool _minimalLogging = true;
  bool _systemWideVoiceTyping = true;
  bool _autoCorrectBeforeTyping = true;
  PostgresConfig _postgresConfig = const PostgresConfig();
  String _postgresPassword = '';

  bool get offlineOnlyMode => _offlineOnlyMode;
  bool get saveRecordingsLocally => _saveRecordingsLocally;
  bool get saveTextHistory => _saveTextHistory;
  int get historyRetentionDays => _historyRetentionDays;
  bool get minimalLogging => _minimalLogging;
  bool get systemWideVoiceTyping => _systemWideVoiceTyping;
  bool get autoCorrectBeforeTyping => _autoCorrectBeforeTyping;
  PostgresConfig get postgresConfig => _postgresConfig;
  String get postgresPassword => _postgresPassword;

  Future<void> initialize() async {
    final db = _database;
    if (db == null) return;
    await db.initialize();
    final map = await db.loadAllSettings();

    _offlineOnlyMode = _parseBool(map['offline_only_mode'], fallback: true);
    _saveRecordingsLocally =
        _parseBool(map['save_recordings_locally'], fallback: true);
    _saveTextHistory = _parseBool(map['save_text_history'], fallback: false);
    _historyRetentionDays =
        int.tryParse(map['history_retention_days'] ?? '') ?? 7;
    _minimalLogging = _parseBool(map['minimal_logging'], fallback: true);
    _systemWideVoiceTyping =
        _parseBool(map['system_wide_voice_typing'], fallback: true);
    _autoCorrectBeforeTyping =
        _parseBool(map['auto_correct_before_typing'], fallback: true);
    _postgresConfig = PostgresConfig(
      enabled: _parseBool(map['pg_enabled'], fallback: false),
      host: map['pg_host'] ?? 'localhost',
      port: int.tryParse(map['pg_port'] ?? '') ?? 5432,
      database: map['pg_database'] ?? 'voxpilot',
      username: map['pg_username'] ?? 'postgres',
      useSsl: _parseBool(map['pg_use_ssl'], fallback: false),
    );

    if (!_saveTextHistory) {
      await db.clearAllHistory();
    } else {
      await db.purgeExpiredHistory(_historyRetentionDays);
    }
    notifyListeners();
  }

  void setOfflineOnlyMode(bool value) {
    if (_offlineOnlyMode == value) return;
    _offlineOnlyMode = value;
    _persist('offline_only_mode', value.toString());
    notifyListeners();
  }

  void setSaveRecordingsLocally(bool value) {
    if (_saveRecordingsLocally == value) return;
    _saveRecordingsLocally = value;
    _persist('save_recordings_locally', value.toString());
    notifyListeners();
  }

  void setSaveTextHistory(bool value) {
    if (_saveTextHistory == value) return;
    _saveTextHistory = value;
    _persist('save_text_history', value.toString());
    if (!value) {
      _database?.clearAllHistory();
    }
    notifyListeners();
  }

  void setHistoryRetentionDays(int days) {
    if (_historyRetentionDays == days) return;
    _historyRetentionDays = days;
    _persist('history_retention_days', days.toString());
    _database?.purgeExpiredHistory(days);
    notifyListeners();
  }

  void setMinimalLogging(bool value) {
    if (_minimalLogging == value) return;
    _minimalLogging = value;
    _persist('minimal_logging', value.toString());
    notifyListeners();
  }

  void setSystemWideVoiceTyping(bool value) {
    if (_systemWideVoiceTyping == value) return;
    _systemWideVoiceTyping = value;
    _persist('system_wide_voice_typing', value.toString());
    notifyListeners();
  }

  void setAutoCorrectBeforeTyping(bool value) {
    if (_autoCorrectBeforeTyping == value) return;
    _autoCorrectBeforeTyping = value;
    _persist('auto_correct_before_typing', value.toString());
    notifyListeners();
  }

  void updatePostgresConfig(PostgresConfig config, {String? password}) {
    _postgresConfig = config;
    if (password != null) {
      _postgresPassword = password;
    }
    _persist('pg_enabled', config.enabled.toString());
    _persist('pg_host', config.host);
    _persist('pg_port', config.port.toString());
    _persist('pg_database', config.database);
    _persist('pg_username', config.username);
    _persist('pg_use_ssl', config.useSsl.toString());
    notifyListeners();
  }

  void _persist(String key, String value) {
    _database?.saveSetting(key, value);
  }

  bool _parseBool(String? raw, {required bool fallback}) {
    if (raw == 'true') return true;
    if (raw == 'false') return false;
    return fallback;
  }
}
