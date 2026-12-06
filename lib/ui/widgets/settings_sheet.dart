import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../audio/audio_recorder_service.dart';
import '../../platform/platform_integration_service.dart';
import '../../settings/app_settings.dart';
import '../../storage/local_database_service.dart';
import '../../storage/postgres_sync_service.dart';

/// Modal sheet for local-first privacy, retention, and optional PostgreSQL sync.
class SettingsSheet extends StatefulWidget {
  const SettingsSheet({
    super.key,
    required this.settings,
    required this.recorderService,
    required this.databaseService,
    required this.postgresSyncService,
    this.platformIntegrationService,
  });

  final AppSettings settings;
  final AudioRecorderService recorderService;
  final LocalDatabaseService databaseService;
  final PostgresSyncService postgresSyncService;
  final PlatformIntegrationService? platformIntegrationService;

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  late final TextEditingController _hostController;
  late final TextEditingController _portController;
  late final TextEditingController _dbController;
  late final TextEditingController _userController;
  late final TextEditingController _passController;
  String? _pgStatusMessage;
  bool _testingPg = false;

  @override
  void initState() {
    super.initState();
    final cfg = widget.settings.postgresConfig;
    _hostController = TextEditingController(text: cfg.host);
    _portController = TextEditingController(text: cfg.port.toString());
    _dbController = TextEditingController(text: cfg.database);
    _userController = TextEditingController(text: cfg.username);
    _passController = TextEditingController(
      text: widget.settings.postgresPassword,
    );
  }

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    _dbController.dispose();
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  void _savePgConfig({bool? enabled, bool? useSsl}) {
    final current = widget.settings.postgresConfig;
    widget.settings.updatePostgresConfig(
      current.copyWith(
        enabled: enabled ?? current.enabled,
        host: _hostController.text.trim(),
        port: int.tryParse(_portController.text.trim()) ?? 5432,
        database: _dbController.text.trim(),
        username: _userController.text.trim(),
        useSsl: useSsl ?? current.useSsl,
      ),
      password: _passController.text,
    );
  }

  Future<void> _testPostgresConnection() async {
    _savePgConfig();
    setState(() {
      _testingPg = true;
      _pgStatusMessage = null;
    });
    final error = await widget.postgresSyncService.testConnection(
      config: widget.settings.postgresConfig,
      password: widget.settings.postgresPassword,
      offlineOnlyMode: widget.settings.offlineOnlyMode,
    );
    if (!mounted) return;
    setState(() {
      _testingPg = false;
      _pgStatusMessage = error ?? 'Connected! Schema voxpilot_history ready.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        final pg = widget.settings.postgresConfig;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Privacy, Retention & Database Settings',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'VoxPilot stores settings and opt-in history locally in SQLite. '
                    'Nothing is uploaded unless you explicitly enable PostgreSQL sync.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: VoxPilotTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Offline-Only Mode'),
                    subtitle: const Text(
                      'Keep all online actions, downloads, and sync disabled.',
                    ),
                    value: widget.settings.offlineOnlyMode,
                    onChanged: widget.settings.setOfflineOnlyMode,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Retain Local Audio Clips'),
                    subtitle: const Text(
                      'Save recorded WAV files locally in app storage.',
                    ),
                    value: widget.settings.saveRecordingsLocally,
                    onChanged: widget.settings.setSaveRecordingsLocally,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Save Text History (Opt-In)'),
                    subtitle: const Text(
                      'Off by default to avoid logging sensitive text.',
                    ),
                    value: widget.settings.saveTextHistory,
                    onChanged: widget.settings.setSaveTextHistory,
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('History Retention'),
                    subtitle: const Text('Automatically purge older SQLite entries.'),
                    trailing: DropdownButton<int>(
                      value: widget.settings.historyRetentionDays,
                      items: const [
                        DropdownMenuItem(value: 0, child: Text('Session only')),
                        DropdownMenuItem(value: 7, child: Text('7 days')),
                        DropdownMenuItem(value: 30, child: Text('30 days')),
                        DropdownMenuItem(value: 90, child: Text('90 days')),
                      ],
                      onChanged: (days) {
                        if (days != null) {
                          widget.settings.setHistoryRetentionDays(days);
                        }
                      },
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Minimal Logging'),
                    subtitle: const Text(
                      'Avoid logging sensitive transcript or audio content.',
                    ),
                    value: widget.settings.minimalLogging,
                    onChanged: widget.settings.setMinimalLogging,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('System-Wide Voice Typing'),
                    subtitle: const Text(
                      'Double-click the floating character or press '
                      'Ctrl+Shift+Space (Windows), or use VoxPilot Voice Keyboard '
                      '(Android) to type into WhatsApp, YouTube, Chrome, or any app.',
                    ),
                    value: widget.settings.systemWideVoiceTyping,
                    onChanged: widget.settings.setSystemWideVoiceTyping,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-Correct Before Typing'),
                    subtitle: const Text(
                      'When the local LLM is loaded, fix grammar & punctuation '
                      'before typing into an external app.',
                    ),
                    value: widget.settings.autoCorrectBeforeTyping,
                    onChanged: widget.settings.setAutoCorrectBeforeTyping,
                  ),
                  if (!kIsWeb &&
                      Platform.isAndroid &&
                      widget.platformIntegrationService != null) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => widget.platformIntegrationService!
                              .openInputMethodSettings(),
                          icon: const Icon(Icons.keyboard_alt_outlined, size: 18),
                          label: const Text('Enable Voice Keyboard'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => widget.platformIntegrationService!
                              .showInputMethodPicker(),
                          icon: const Icon(Icons.swap_horiz, size: 18),
                          label: const Text('Switch Keyboard'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  const Divider(height: 20),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text(
                      'Optional PostgreSQL Sync (Online)',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      pg.enabled
                          ? '${pg.host}:${pg.port}/${pg.database}'
                          : 'Disabled (local SQLite only)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: VoxPilotTheme.textSecondary,
                      ),
                    ),
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Enable PostgreSQL Sync'),
                        value: pg.enabled,
                        onChanged: (val) => _savePgConfig(enabled: val),
                      ),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: _hostController,
                              decoration: const InputDecoration(labelText: 'Host'),
                              onChanged: (_) => _savePgConfig(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _portController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Port'),
                              onChanged: (_) => _savePgConfig(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _dbController,
                              decoration:
                                  const InputDecoration(labelText: 'Database'),
                              onChanged: (_) => _savePgConfig(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _userController,
                              decoration:
                                  const InputDecoration(labelText: 'Username'),
                              onChanged: (_) => _savePgConfig(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _passController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password (session only, not stored in SQLite)',
                        ),
                        onChanged: (_) => _savePgConfig(),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Require SSL'),
                        value: pg.useSsl,
                        onChanged: (val) => _savePgConfig(useSsl: val),
                      ),
                      if (_pgStatusMessage != null) ...[
                        Text(
                          _pgStatusMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: VoxPilotTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      OutlinedButton.icon(
                        onPressed: _testingPg ? null : _testPostgresConnection,
                        icon: const Icon(Icons.storage_rounded, size: 18),
                        label: Text(
                          _testingPg ? 'Testing...' : 'Test PostgreSQL Connection',
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('System-Wide Voice Typing'),
                    subtitle: const Text(
                      'Double-click the floating character or press '
                      'Ctrl+Shift+Space (Windows), or use VoxPilot Voice Keyboard '
                      '(Android) to type into WhatsApp, YouTube, Chrome, or any app.',
                    ),
                    value: widget.settings.systemWideVoiceTyping,
                    onChanged: widget.settings.setSystemWideVoiceTyping,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-Correct Before Typing'),
                    subtitle: const Text(
                      'When the local LLM is loaded, fix grammar & punctuation '
                      'before typing into an external app.',
                    ),
                    value: widget.settings.autoCorrectBeforeTyping,
                    onChanged: widget.settings.setAutoCorrectBeforeTyping,
                  ),
                  if (!kIsWeb &&
                      Platform.isAndroid &&
                      widget.platformIntegrationService != null) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => widget.platformIntegrationService!
                              .openInputMethodSettings(),
                          icon: const Icon(Icons.keyboard_alt_outlined, size: 18),
                          label: const Text('Enable Voice Keyboard'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => widget.platformIntegrationService!
                              .showInputMethodPicker(),
                          icon: const Icon(Icons.swap_horiz, size: 18),
                          label: const Text('Switch Keyboard'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  const Divider(height: 20),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final count =
                              await widget.recorderService.clearAllClips();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  count == 0
                                      ? 'No local recordings to delete.'
                                      : 'Deleted $count local recording(s).',
                                ),
                              ),
                            );
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: VoxPilotTheme.recordingRed,
                          side: const BorderSide(
                            color: VoxPilotTheme.recordingRed,
                          ),
                        ),
                        icon: const Icon(Icons.delete_forever_rounded),
                        label: const Text('Delete All Recordings'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final count =
                              await widget.databaseService.clearAllHistory();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  count == 0
                                      ? 'No text history to delete.'
                                      : 'Deleted $count history entry(ies).',
                                ),
                              ),
                            );
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: VoxPilotTheme.recordingRed,
                          side: const BorderSide(
                            color: VoxPilotTheme.recordingRed,
                          ),
                        ),
                        icon: const Icon(Icons.history_toggle_off_rounded),
                        label: const Text('Delete All Text History'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
