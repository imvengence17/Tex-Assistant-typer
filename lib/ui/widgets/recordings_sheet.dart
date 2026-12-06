import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../audio/audio_recorder_service.dart';
import '../../audio/recording_models.dart';
import '../../storage/history_models.dart';
import '../../storage/local_database_service.dart';

/// Modal sheet displaying local WAV clips and opt-in SQLite text history.
class RecordingsSheet extends StatefulWidget {
  const RecordingsSheet({
    super.key,
    required this.recorderService,
    required this.databaseService,
    required this.canTranscribe,
    required this.canSyncPostgres,
    required this.onTranscribeClip,
    required this.onRestoreHistoryText,
    required this.onSyncPostgres,
  });

  final AudioRecorderService recorderService;
  final LocalDatabaseService databaseService;
  final bool canTranscribe;
  final bool canSyncPostgres;
  final Future<void> Function(AudioRecordingClip clip) onTranscribeClip;
  final ValueChanged<String> onRestoreHistoryText;
  final Future<String> Function(List<HistoryEntry> entries) onSyncPostgres;

  @override
  State<RecordingsSheet> createState() => _RecordingsSheetState();
}

class _RecordingsSheetState extends State<RecordingsSheet> {
  List<HistoryEntry> _history = [];
  bool _loadingHistory = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final items = await widget.databaseService.listHistory();
    if (!mounted) return;
    setState(() {
      _history = items;
      _loadingHistory = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: SafeArea(
        child: SizedBox(
          height: 440,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TabBar(
                  tabs: [
                    Tab(text: 'Audio Clips'),
                    Tab(text: 'Text History (SQLite)'),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: TabBarView(
                    children: [
                      _buildAudioTab(),
                      _buildHistoryTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAudioTab() {
    return ListenableBuilder(
      listenable: widget.recorderService,
      builder: (context, _) {
        final clips = widget.recorderService.clips;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Stored locally on device only',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: VoxPilotTheme.textSecondary,
                  ),
                ),
                if (clips.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => widget.recorderService.clearAllClips(),
                    icon: const Icon(
                      Icons.delete_sweep_rounded,
                      color: VoxPilotTheme.recordingRed,
                      size: 18,
                    ),
                    label: const Text(
                      'Delete All',
                      style: TextStyle(color: VoxPilotTheme.recordingRed),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (clips.isEmpty)
              const Expanded(
                child: Center(
                  child: Text(
                    'No local recordings yet.',
                    style: TextStyle(color: VoxPilotTheme.textSecondary),
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  itemCount: clips.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final clip = clips[index];
                    final time =
                        '${clip.createdAt.hour.toString().padLeft(2, '0')}:'
                        '${clip.createdAt.minute.toString().padLeft(2, '0')}:'
                        '${clip.createdAt.second.toString().padLeft(2, '0')}';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.audiotrack_rounded,
                        color: VoxPilotTheme.accent,
                      ),
                      title: Text(
                        'Clip at $time (${clip.formattedDuration})',
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        '${clip.formattedSize} • 16 kHz mono WAV',
                        style: const TextStyle(
                          fontSize: 12,
                          color: VoxPilotTheme.textSecondary,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.canTranscribe)
                            IconButton(
                              tooltip: 'Transcribe locally',
                              onPressed: () async {
                                Navigator.of(context).pop();
                                await widget.onTranscribeClip(clip);
                              },
                              icon: const Icon(
                                Icons.subtitles_outlined,
                                color: VoxPilotTheme.accent,
                              ),
                            ),
                          IconButton(
                            tooltip: 'Delete clip',
                            onPressed: () =>
                                widget.recorderService.deleteClip(clip),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: VoxPilotTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildHistoryTab() {
    if (_loadingHistory) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (widget.canSyncPostgres && _history.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () async {
                  final message = await widget.onSyncPostgres(_history);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(message)),
                    );
                  }
                },
                icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                label: const Text('Sync PostgreSQL'),
              )
            else
              const Text(
                'Opt-in local SQLite history',
                style: TextStyle(
                  fontSize: 12.5,
                  color: VoxPilotTheme.textSecondary,
                ),
              ),
            if (_history.isNotEmpty)
              TextButton.icon(
                onPressed: () async {
                  await widget.databaseService.clearAllHistory();
                  await _loadHistory();
                },
                icon: const Icon(
                  Icons.delete_sweep_rounded,
                  color: VoxPilotTheme.recordingRed,
                  size: 18,
                ),
                label: const Text(
                  'Clear History',
                  style: TextStyle(color: VoxPilotTheme.recordingRed),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_history.isEmpty)
          const Expanded(
            child: Center(
              child: Text(
                'No saved text history (enable in Settings if desired).',
                textAlign: TextAlign.center,
                style: TextStyle(color: VoxPilotTheme.textSecondary),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              itemCount: _history.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final item = _history[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    item.outputText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${item.mode} • ${item.intent}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: VoxPilotTheme.textSecondary,
                    ),
                  ),
                  onTap: () {
                    widget.onRestoreHistoryText(item.outputText);
                    Navigator.of(context).pop();
                  },
                  trailing: IconButton(
                    tooltip: 'Delete entry',
                    onPressed: () async {
                      await widget.databaseService.deleteHistoryEntry(item.id);
                      await _loadHistory();
                    },
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: VoxPilotTheme.textSecondary,
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
