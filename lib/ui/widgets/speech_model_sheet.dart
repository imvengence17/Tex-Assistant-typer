import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../settings/app_settings.dart';
import '../../speech/speech_status.dart';
import '../../speech/whisper_speech_service.dart';

/// Modal sheet for selecting, downloading, or deleting local Whisper GGML models.
class SpeechModelSheet extends StatelessWidget {
  const SpeechModelSheet({
    super.key,
    required this.speechService,
    required this.settings,
  });

  final WhisperSpeechService speechService;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([speechService, settings]),
      builder: (context, _) {
        final status = speechService.status;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Local Whisper Speech Models',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Speech recognition runs 100% locally via whisper.cpp. '
                    'Automatic tiering picks tiny.en on mobile and base.en on desktop.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: VoxPilotTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final preset in WhisperModelPreset.values) ...[
                    _PresetTile(
                      preset: preset,
                      isSelected: status.preset == preset,
                      enabled: !status.isBusy,
                      onTap: () => speechService.selectModel(preset),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (status.modelDirectory != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: VoxPilotTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: VoxPilotTheme.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Local Model Directory',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: VoxPilotTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            status.modelDirectory!,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (status.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      status.errorMessage!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: VoxPilotTheme.recordingRed,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (status.state == SpeechEngineState.downloading) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 8),
                    Text(
                      'Downloading ${status.preset.displayName} (${status.preset.approxSize})...',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: VoxPilotTheme.textSecondary,
                      ),
                    ),
                  ] else if (status.isReady) ...[
                    OutlinedButton.icon(
                      onPressed: status.isBusy
                          ? null
                          : speechService.deleteSelectedModel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: VoxPilotTheme.recordingRed,
                        side: const BorderSide(
                          color: VoxPilotTheme.recordingRed,
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: Text('Remove ${status.preset.displayName} Model'),
                    ),
                  ] else ...[
                    FilledButton.icon(
                      onPressed: status.isBusy
                          ? null
                          : () => speechService.downloadSelectedModel(
                                offlineOnlyMode: settings.offlineOnlyMode,
                              ),
                      icon: const Icon(Icons.download_rounded),
                      label: Text(
                        'Download ${status.preset.displayName} (${status.preset.approxSize})',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.preset,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
  });

  final WhisperModelPreset preset;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? VoxPilotTheme.accentSoft.withValues(alpha: 0.45)
              : VoxPilotTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? VoxPilotTheme.accent : VoxPilotTheme.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: isSelected
                  ? VoxPilotTheme.accent
                  : VoxPilotTheme.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        preset.displayName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        preset.approxSize,
                        style: const TextStyle(
                          fontSize: 12,
                          color: VoxPilotTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    preset.hardwareNote,
                    style: const TextStyle(
                      fontSize: 12,
                      color: VoxPilotTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
